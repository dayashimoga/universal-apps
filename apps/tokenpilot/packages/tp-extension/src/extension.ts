import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import * as vscode from "vscode";
import {
  injectWorkspaceRuleBlock,
  probeMcpHealth,
  readMcpTokenPilotEntry,
} from "./mcpRules.js";
import {
  ConnectionInfo,
  CoreClientManager,
  HealthStatus,
  IndexStatusSummary,
  resolveCoreBinaryPath,
} from "./rpcClient.js";
import { IndexWatchCoordinator } from "./watchCoordinator.js";
import { WebviewInboundMessage, WebviewMessageRouter } from "./webviewHost.js";

interface SidebarState {
  health: HealthStatus | null;
  indexStatus: IndexStatusSummary | null;
  savedTokens: number;
  connection: ConnectionInfo;
}

class StatusTreeProvider implements vscode.TreeDataProvider<vscode.TreeItem> {
  private readonly emitter = new vscode.EventEmitter<vscode.TreeItem | undefined>();
  readonly onDidChangeTreeData = this.emitter.event;
  private state: SidebarState = {
    health: null,
    indexStatus: null,
    savedTokens: 0,
    connection: {
      mode: "offline",
      binaryPath: null,
      daemonUrl: "http://127.0.0.1:4173/rpc",
      lastError: null,
    },
  };

  updateState(next: Partial<SidebarState>): void {
    this.state = { ...this.state, ...next };
    this.emitter.fire(undefined);
  }

  getTreeItem(element: vscode.TreeItem): vscode.TreeItem {
    return element;
  }

  private actionItem(
    label: string,
    iconId: string,
    command: string,
    tooltip: string,
  ): vscode.TreeItem {
    const item = new vscode.TreeItem(label, vscode.TreeItemCollapsibleState.None);
    item.iconPath = new vscode.ThemeIcon(iconId);
    item.command = { command, title: label };
    item.tooltip = tooltip;
    return item;
  }

  getChildren(): vscode.TreeItem[] {
    const { health, indexStatus, savedTokens, connection } = this.state;
    const items: vscode.TreeItem[] = [];

    if (health) {
      const via = connection.mode === "http-daemon" ? "HTTP Daemon" : "Local Binary";
      items.push(
        this.actionItem(
          `Core: ${health.status} (v${health.core_version} • ${via})`,
          "pass-filled",
          "tokenpilot.healthCheck",
          `Connected via ${via} (${connection.binaryPath ?? connection.daemonUrl}). Click to re-verify.`,
        ),
        this.actionItem(
          `Privacy: ${health.local_only ? "100% Local-Only" : "Remote Opt-In"}`,
          "shield",
          "tokenpilot.openDashboard",
          "Workspace data stays local unless Remote Opt-In is explicitly enabled.",
        ),
      );
    } else {
      items.push(
        this.actionItem(
          connection.lastError ? "Core Offline — Click to Retry Health Check" : "Click to Check Core Health",
          "warning",
          "tokenpilot.healthCheck",
          connection.lastError ?? "Probe local tokenpilot binary or http://127.0.0.1:4173/rpc daemon.",
        ),
      );
    }

    if (indexStatus) {
      items.push(
        this.actionItem(
          `Indexed: ${indexStatus.files_total} files • ${indexStatus.symbols_total} symbols • ${indexStatus.edges_total} edges`,
          "database",
          "tokenpilot.indexWorkspace",
          "Click to re-index workspace AST, FTS5, and TF-IDF semantic vectors.",
        ),
      );
    } else {
      items.push(
        this.actionItem(
          "Index Workspace (AST + Knowledge Graph)",
          "database",
          "tokenpilot.indexWorkspace",
          "Build local Tree-sitter AST, call graph, and TF-IDF index.",
        ),
      );
    }

    items.push(
      this.actionItem(
        savedTokens > 0
          ? `Open Workbench (${savedTokens} tokens saved locally)`
          : "Open Knowledge Graph & Prompt Workbench",
        "graph",
        "tokenpilot.openDashboard",
        "Open interactive Graph, Prompt Optimizer, Intelligence, Memory, Context Pack & Analytics.",
      ),
      this.actionItem(
        "Pack Minimal Context from Selection",
        "package",
        "tokenpilot.contextPackSelection",
        "Extract minimal AST/TF-IDF slices matching your selected symbol or query and copy to clipboard.",
      ),
      this.actionItem(
        "Setup Antigravity / VS Code MCP (16 Tools)",
        "plug",
        "tokenpilot.installMcpConfig",
        "Copy or write MCP server config so AI agents query tp_context_pack instead of whole files.",
      ),
      this.actionItem(
        "Verify MCP & Inject Workspace Rules",
        "check-all",
        "tokenpilot.verifyAndInjectMcpRules",
        "Probe ~/.gemini/antigravity/mcp_config.json tp_health (2s) and inject tp_context_pack-first rules into .cursorrules / AGENTS.md.",
      ),
    );

    return items;
  }
}

function buildWebviewHtml(panel: vscode.WebviewPanel, extensionPath: string): string {
  const mediaRoot = path.join(extensionPath, "media", "webview");
  const indexHtmlPath = path.join(mediaRoot, "index.html");
  if (!fs.existsSync(indexHtmlPath)) {
    return `<!doctype html><html lang="en"><body style="background:#07090F;color:#E2E8F0;font-family:sans-serif;padding:24px;"><h2>TokenPilot Workbench</h2><p>Webview bundle missing at ${indexHtmlPath}. Run <code>pnpm build</code>.</p></body></html>`;
  }
  let html = fs.readFileSync(indexHtmlPath, "utf8");
  const baseUri = panel.webview.asWebviewUri(vscode.Uri.file(mediaRoot)).toString();
  html = html.replace(/(href|src)="\/?assets\//g, `$1="${baseUri}/assets/`);
  return html;
}

function formatContextPackMarkdown(query: string, res: Record<string, unknown>): string {
  const tokens = Number(res.total_estimated_tokens ?? 0);
  const raw = Number(res.raw_workspace_tokens_estimate ?? 0);
  const pct = Number(res.reduction_vs_raw_pct ?? 0).toFixed(1);
  const chunks = Array.isArray(res.chunks) ? res.chunks : [];
  const lines = [
    `# TokenPilot Minimal Context Pack: "${query}"`,
    `> **Budgeted:** ${tokens} tokens vs ~${raw} raw workspace tokens (**${pct}% saved**, ${chunks.length} slices)`,
    "",
  ];
  for (const ch of chunks as Array<Record<string, unknown>>) {
    lines.push(
      `## ${String(ch.rel_path ?? "")}:${String(ch.start_line ?? 1)}-${String(ch.end_line ?? 1)} (${String(ch.symbol_name ?? "")})`,
      "```",
      String(ch.snippet ?? "").trimEnd(),
      "```",
      "",
    );
  }
  return lines.join("\n");
}

let activeClient: CoreClientManager | undefined;
let activePanel: vscode.WebviewPanel | undefined;

export async function activate(context: vscode.ExtensionContext): Promise<void> {
  const cfg = vscode.workspace.getConfiguration("tokenpilot");
  const workspaceRoot = vscode.workspace.workspaceFolders?.[0]?.uri.fsPath ?? process.cwd();
  const localOnly = cfg.get<boolean>("privacy.localOnly") ?? true;
  const daemonUrl = cfg.get<string>("daemonUrl") || "http://127.0.0.1:4173/rpc";
  const resolvedBin = resolveCoreBinaryPath({
    configuredPath: cfg.get<string>("coreBinaryPath"),
    extensionPath: context.extensionPath,
    workspaceRoot,
  });

  const statusProvider = new StatusTreeProvider();
  const statusBar = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, 50);
  statusBar.command = "tokenpilot.openDashboard";
  statusBar.text = "$(pulse) TokenPilot: Connecting...";
  statusBar.tooltip = "Open TokenPilot Knowledge Graph & Prompt Workbench";
  statusBar.show();

  const client = new CoreClientManager(resolvedBin, workspaceRoot, localOnly, daemonUrl);
  activeClient = client;

  const router = new WebviewMessageRouter(
    (method, params) => client.call(method, params),
    async (relPath, line) => {
      const target = vscode.Uri.file(path.join(workspaceRoot, relPath));
      const doc = await vscode.workspace.openTextDocument(target);
      const lineIdx = Math.max(0, (line ?? 1) - 1);
      const pos = new vscode.Position(lineIdx, 0);
      await vscode.window.showTextDocument(doc, { selection: new vscode.Range(pos, pos) });
    },
    async (text) => {
      await vscode.env.clipboard.writeText(text);
    },
  );

  const ensureDashboardPanel = (): vscode.WebviewPanel => {
    if (activePanel) {
      activePanel.reveal(vscode.ViewColumn.One);
      return activePanel;
    }
    const mediaRoot = vscode.Uri.file(path.join(context.extensionPath, "media", "webview"));
    const panel = vscode.window.createWebviewPanel(
      "tokenpilotDashboard",
      "TokenPilot Knowledge Workbench",
      vscode.ViewColumn.One,
      { enableScripts: true, retainContextWhenHidden: true, localResourceRoots: [mediaRoot] },
    );
    panel.webview.html = buildWebviewHtml(panel, context.extensionPath);
    panel.webview.onDidReceiveMessage(async (msg: WebviewInboundMessage) => {
      const resp = await router.handle(msg);
      if (resp) {
        await panel.webview.postMessage(resp);
      }
    });
    panel.onDidDispose(() => {
      if (activePanel === panel) {
        activePanel = undefined;
      }
    });
    activePanel = panel;
    return panel;
  };

  const refreshHealthAndStats = async (silent = false): Promise<void> => {
    try {
      const health = await client.ping();
      const idx = await client.call<IndexStatusSummary>("index.status").catch(() => null);
      const analytics = await client
        .call<{ saved_tokens_total?: number }>("analytics.summary", { limit: 50 })
        .catch(() => null);
      const conn = client.getConnectionInfo();
      statusProvider.updateState({
        health,
        indexStatus: idx,
        savedTokens: Number(analytics?.saved_tokens_total ?? 0),
        connection: conn,
      });
      const via = conn.mode === "http-daemon" ? "Daemon" : "Local";
      const fileHint = idx ? ` • ${idx.files_total} files` : "";
      statusBar.text = `$(pulse) TokenPilot v${health.core_version} (${via}${fileHint})`;
      if (!silent) {
        vscode.window.showInformationMessage(
          `TokenPilot Core OK via ${via} (v${health.core_version}, ${health.local_only ? "Local-Only" : "Remote Opt-In"}${fileHint})`,
        );
      }
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      statusProvider.updateState({ health: null, connection: client.getConnectionInfo() });
      statusBar.text = "$(warning) TokenPilot: Core Offline";
      if (!silent) {
        const pick = await vscode.window.showWarningMessage(
          `TokenPilot Core offline: ${msg}`,
          "Set Binary Path",
          "Retry",
        );
        if (pick === "Set Binary Path") {
          await vscode.commands.executeCommand("workbench.action.openSettings", "tokenpilot");
        } else if (pick === "Retry") {
          await refreshHealthAndStats(false);
        }
      }
    }
  };

  const runIndexWorkspace = async (): Promise<void> => {
    try {
      const stats = await client.call("index.run");
      await refreshHealthAndStats(true);
      if (activePanel) {
        await activePanel.webview.postMessage({ type: "indexUpdated", stats });
      }
      vscode.window.showInformationMessage("TokenPilot: Workspace AST, Graph & TF-IDF index updated.");
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      vscode.window.showErrorMessage(`TokenPilot index failed: ${msg}`);
    }
  };

  const installMcpConfig = async (): Promise<void> => {
    const conn = client.getConnectionInfo();
    const binCmd = conn.binaryPath ?? resolvedBin ?? "tokenpilot";
    const mcpEntry = {
      command: binCmd,
      args: ["mcp", "--workspace", workspaceRoot],
    };
    const agyConfigPath = path.join(os.homedir(), ".gemini", "antigravity", "mcp_config.json");
    const snippet = JSON.stringify({ mcpServers: { tokenpilot: mcpEntry } }, null, 2);
    await vscode.env.clipboard.writeText(snippet);

    const hasAgyConfig = fs.existsSync(path.dirname(agyConfigPath));
    const buttons = hasAgyConfig ? ["Write to Antigravity mcp_config.json", "Copy Snippet Only"] : ["OK"];
    const choice = await vscode.window.showInformationMessage(
      `TokenPilot MCP config copied to clipboard (16 tools via "${binCmd} mcp").${hasAgyConfig ? " Register directly in Antigravity?" : ""}`,
      ...buttons,
    );
    if (choice === "Write to Antigravity mcp_config.json") {
      try {
        let current: Record<string, unknown> = { mcpServers: {} };
        if (fs.existsSync(agyConfigPath)) {
          current = JSON.parse(fs.readFileSync(agyConfigPath, "utf8")) as Record<string, unknown>;
        }
        const servers = ((current.mcpServers as Record<string, unknown>) ?? {});
        servers.tokenpilot = mcpEntry;
        current.mcpServers = servers;
        fs.writeFileSync(agyConfigPath, JSON.stringify(current, null, 2) + "\n", "utf8");
        vscode.window.showInformationMessage(`Registered "tokenpilot" MCP server in ${agyConfigPath}.`);
      } catch (err) {
        const msg = err instanceof Error ? err.message : String(err);
        vscode.window.showErrorMessage(`Could not update ${agyConfigPath}: ${msg}`);
      }
    }
  };

  const verifyAndInjectMcpRules = async (): Promise<void> => {
    const agyConfigPath = path.join(os.homedir(), ".gemini", "antigravity", "mcp_config.json");
    const entry = readMcpTokenPilotEntry(agyConfigPath);
    if (!entry.ok) {
      const pick = await vscode.window.showWarningMessage(
        `TokenPilot MCP check failed: ${entry.error}`,
        "Setup MCP Config",
      );
      if (pick === "Setup MCP Config") {
        await installMcpConfig();
      }
      return;
    }

    const probe = await probeMcpHealth(entry.command, entry.args, 2000);
    if (!probe.ok) {
      vscode.window.showErrorMessage(
        `TokenPilot MCP tp_health probe failed (${probe.latencyMs}ms): ${probe.message}`,
      );
      return;
    }

    const choice = await vscode.window.showInformationMessage(
      `TokenPilot MCP tp_health OK (${probe.latencyMs}ms). Inject tp_context_pack-first rule block into workspace?`,
      "Inject .cursorrules & AGENTS.md",
      "Inject .cursorrules Only",
      "Skip",
    );
    if (!choice || choice === "Skip") {
      return;
    }
    const targets =
      choice === "Inject .cursorrules & AGENTS.md"
        ? [path.join(workspaceRoot, ".cursorrules"), path.join(workspaceRoot, "AGENTS.md")]
        : [path.join(workspaceRoot, ".cursorrules")];
    const results = targets.map((t) => injectWorkspaceRuleBlock(t));
    const summary = results
      .map((r) => `${path.basename(r.path)}: ${r.action}`)
      .join(", ");
    vscode.window.showInformationMessage(`TokenPilot rules synced (${summary}).`);
  };

  const buildContextPackForSelection = async (): Promise<void> => {
    const editor = vscode.window.activeTextEditor;
    let query = editor ? editor.document.getText(editor.selection).trim() : "";
    if (!query) {
      query =
        (await vscode.window.showInputBox({
          prompt: "Enter symbol or task query for TokenPilot minimal Context Pack",
          placeHolder: "e.g. handle_rpc_line context budget",
        })) ?? "";
    }
    if (!query.trim()) {
      return;
    }
    try {
      const pack = (await client.call("context.pack", {
        query: query.trim(),
        token_budget: 1800,
        max_items: 8,
        include_neighbors: true,
      })) as Record<string, unknown>;
      const md = formatContextPackMarkdown(query.trim(), pack);
      await vscode.env.clipboard.writeText(md);
      const pct = Number(pack.reduction_vs_raw_pct ?? 0).toFixed(1);
      const tokens = Number(pack.total_estimated_tokens ?? 0);
      vscode.window.showInformationMessage(
        `TokenPilot Context Pack copied (${tokens} tokens, ${pct}% smaller than full-file reads).`,
      );
      ensureDashboardPanel();
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      vscode.window.showErrorMessage(`TokenPilot Context Pack failed: ${msg}`);
    }
  };

  const autoWatch = cfg.get<boolean>("indexing.autoWatch") ?? true;
  const debounceMs = cfg.get<number>("indexing.debounceMs") ?? 800;

  const watchCoordinator = new IndexWatchCoordinator(debounceMs, {
    runIndex: () => client.call("index.run"),
    onComplete: async (stats) => {
      await refreshHealthAndStats(true);
      if (activePanel) {
        await activePanel.webview.postMessage({ type: "indexUpdated", stats });
      }
    },
    onError: (err) => {
      const msg = err instanceof Error ? err.message : String(err);
      statusProvider.updateState({
        health: null,
        connection: { ...client.getConnectionInfo(), mode: "offline", lastError: msg },
      });
    },
  });

  const watcherDisposables: vscode.Disposable[] = [watchCoordinator];
  if (autoWatch) {
    const fsWatcher = vscode.workspace.createFileSystemWatcher("**/*");
    watcherDisposables.push(
      fsWatcher,
      fsWatcher.onDidChange((uri) => watchCoordinator.notifyChange(uri.fsPath)),
      fsWatcher.onDidCreate((uri) => watchCoordinator.notifyChange(uri.fsPath)),
      fsWatcher.onDidDelete((uri) => watchCoordinator.notifyChange(uri.fsPath)),
      vscode.workspace.onDidSaveTextDocument((doc) =>
        watchCoordinator.notifyChange(doc.uri.fsPath),
      ),
    );
  }

  context.subscriptions.push(
    statusBar,
    ...watcherDisposables,
    vscode.window.registerTreeDataProvider("tokenpilot.statusView", statusProvider),
    vscode.commands.registerCommand("tokenpilot.healthCheck", () => refreshHealthAndStats(false)),
    vscode.commands.registerCommand("tokenpilot.indexWorkspace", runIndexWorkspace),
    vscode.commands.registerCommand("tokenpilot.openDashboard", () => {
      ensureDashboardPanel();
    }),
    vscode.commands.registerCommand("tokenpilot.contextPackSelection", buildContextPackForSelection),
    vscode.commands.registerCommand("tokenpilot.installMcpConfig", installMcpConfig),
    vscode.commands.registerCommand("tokenpilot.verifyAndInjectMcpRules", verifyAndInjectMcpRules),
    vscode.commands.registerCommand("tokenpilot.captureSelection", async () => {
      const editor = vscode.window.activeTextEditor;
      const text = editor ? editor.document.getText(editor.selection) : "";
      if (!text.trim()) {
        vscode.window.showInformationMessage("TokenPilot: Select prompt text in the editor first.");
        return;
      }
      const panel = ensureDashboardPanel();
      await panel.webview.postMessage({ type: "capturedPrompt", source: "selection", text });
    }),
    vscode.commands.registerCommand("tokenpilot.captureClipboard", async () => {
      const text = await vscode.env.clipboard.readText();
      if (!text.trim()) {
        vscode.window.showInformationMessage("TokenPilot: Clipboard is empty.");
        return;
      }
      const panel = ensureDashboardPanel();
      await panel.webview.postMessage({ type: "capturedPrompt", source: "clipboard", text });
    }),
    { dispose: () => client.stop() },
  );

  // Immediately populate live status on startup so the sidebar shows real metrics instead of an inert stub.
  void refreshHealthAndStats(true);
}

export function deactivate(): void {
  activeClient?.stop();
  activeClient = undefined;
}
