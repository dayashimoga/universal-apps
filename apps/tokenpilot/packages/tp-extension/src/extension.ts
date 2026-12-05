import * as fs from "node:fs";
import * as path from "node:path";
import * as vscode from "vscode";
import { HealthStatus, StdioRpcClient } from "./rpcClient.js";
import { IndexWatchCoordinator } from "./watchCoordinator.js";
import { WebviewInboundMessage, WebviewMessageRouter } from "./webviewHost.js";

class StatusTreeProvider implements vscode.TreeDataProvider<vscode.TreeItem> {
  private readonly emitter = new vscode.EventEmitter<vscode.TreeItem | undefined>();
  readonly onDidChangeTreeData = this.emitter.event;
  private latest: HealthStatus | null = null;
  private lastError: string | null = null;

  updateStatus(status: HealthStatus | null, error: string | null = null): void {
    this.latest = status;
    this.lastError = error;
    this.emitter.fire(undefined);
  }

  getTreeItem(element: vscode.TreeItem): vscode.TreeItem {
    return element;
  }

  getChildren(): vscode.TreeItem[] {
    if (this.lastError) {
      return [new vscode.TreeItem(`Error: ${this.lastError}`)];
    }
    if (!this.latest) {
      return [new vscode.TreeItem("Core: Click Health Check or Open Dashboard")];
    }
    return [
      new vscode.TreeItem(`Core Status: ${this.latest.status} (v${this.latest.core_version})`),
      new vscode.TreeItem(`Privacy Mode: ${this.latest.local_only ? "Local-Only" : "Remote Opt-In"}`),
      new vscode.TreeItem(`Workspace: ${this.latest.workspace_root}`),
    ];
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

let activeClient: StdioRpcClient | undefined;
let activePanel: vscode.WebviewPanel | undefined;

export async function activate(context: vscode.ExtensionContext): Promise<void> {
  const cfg = vscode.workspace.getConfiguration("tokenpilot");
  const binaryPath = cfg.get<string>("coreBinaryPath") || "tokenpilot";
  const localOnly = cfg.get<boolean>("privacy.localOnly") ?? true;
  const workspaceRoot = vscode.workspace.workspaceFolders?.[0]?.uri.fsPath ?? process.cwd();

  const statusProvider = new StatusTreeProvider();
  const statusBar = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, 50);
  statusBar.command = "tokenpilot.openDashboard";
  statusBar.text = "$(pulse) TokenPilot: Local";
  statusBar.show();

  const client = new StdioRpcClient(binaryPath, workspaceRoot, localOnly);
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

  const runHealth = async (): Promise<void> => {
    try {
      const health = await client.ping();
      statusProvider.updateStatus(health, null);
      statusBar.text = `$(pulse) TokenPilot v${health.core_version}`;
      vscode.window.showInformationMessage(
        `TokenPilot Core OK (${health.core_version}, ${health.local_only ? "Local-Only" : "Remote Opt-In"})`,
      );
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      statusProvider.updateStatus(null, msg);
      statusBar.text = "$(warning) TokenPilot: Core Offline";
      vscode.window.showWarningMessage(`TokenPilot Core check failed: ${msg}`);
    }
  };

  const autoWatch = cfg.get<boolean>("indexing.autoWatch") ?? true;
  const debounceMs = cfg.get<number>("indexing.debounceMs") ?? 800;

  const watchCoordinator = new IndexWatchCoordinator(debounceMs, {
    runIndex: () => client.call("index.run"),
    onComplete: async (stats) => {
      try {
        const health = await client.ping();
        statusProvider.updateStatus(health, null);
        statusBar.text = `$(pulse) TokenPilot v${health.core_version}`;
      } catch {
        // ignore transient ping failure
      }
      if (activePanel) {
        await activePanel.webview.postMessage({ type: "indexUpdated", stats });
      }
    },
    onError: (err) => {
      const msg = err instanceof Error ? err.message : String(err);
      statusProvider.updateStatus(null, msg);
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
    vscode.commands.registerCommand("tokenpilot.healthCheck", runHealth),
    vscode.commands.registerCommand("tokenpilot.openDashboard", () => {
      ensureDashboardPanel();
    }),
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
}

export function deactivate(): void {
  activeClient?.stop();
  activeClient = undefined;
}
