import * as vscode from "vscode";
import { HealthStatus, StdioRpcClient } from "./rpcClient.js";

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
      return [new vscode.TreeItem("Core: Initializing...")];
    }
    return [
      new vscode.TreeItem(`Core Status: ${this.latest.status} (v${this.latest.core_version})`),
      new vscode.TreeItem(`Privacy Mode: ${this.latest.local_only ? "Local-Only" : "Remote Opt-In"}`),
      new vscode.TreeItem(`Workspace: ${this.latest.workspace_root}`),
    ];
  }
}

let activeClient: StdioRpcClient | undefined;

export async function activate(context: vscode.ExtensionContext): Promise<void> {
  const cfg = vscode.workspace.getConfiguration("tokenpilot");
  const binaryPath = cfg.get<string>("coreBinaryPath") || "tokenpilot";
  const localOnly = cfg.get<boolean>("privacy.localOnly") ?? true;
  const workspaceRoot = vscode.workspace.workspaceFolders?.[0]?.uri.fsPath ?? process.cwd();

  const statusProvider = new StatusTreeProvider();
  const statusBar = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, 50);
  statusBar.command = "tokenpilot.healthCheck";
  statusBar.text = "$(pulse) TokenPilot: Local";
  statusBar.show();

  const client = new StdioRpcClient(binaryPath, workspaceRoot, localOnly);
  activeClient = client;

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

  context.subscriptions.push(
    statusBar,
    vscode.window.registerTreeDataProvider("tokenpilot.statusView", statusProvider),
    vscode.commands.registerCommand("tokenpilot.healthCheck", runHealth),
    vscode.commands.registerCommand("tokenpilot.openDashboard", () => {
      const panel = vscode.window.createWebviewPanel(
        "tokenpilotDashboard",
        "TokenPilot Knowledge Workbench",
        vscode.ViewColumn.One,
        { enableScripts: true },
      );
      panel.webview.html = `<!doctype html><html lang="en"><body style="background:#07090F;color:#E2E8F0;font-family:sans-serif;padding:24px;"><h2>TokenPilot Workbench</h2><p>Core bridge active for <code>${workspaceRoot}</code>.</p></body></html>`;
    }),
    { dispose: () => client.stop() },
  );
}

export function deactivate(): void {
  activeClient?.stop();
  activeClient = undefined;
}
