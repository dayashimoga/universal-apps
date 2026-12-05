const IGNORED_SEGMENTS = [
  "/.git/",
  "/.tokenpilot/",
  "/node_modules/",
  "/target/",
  "/dist/",
  "/out/",
  "/coverage/",
  "/build/",
  "/.dart_tool/",
];

const IGNORED_SUFFIXES = [".db-wal", ".db-shm", ".vsix", ".tmp", ".log"];

/**
 * Filter workspace file watcher paths so SQLite writes, VCS metadata, and build outputs
 * do not trigger recursive re-index loops.
 */
export function shouldIgnoreWatchPath(fsPath: string): boolean {
  const normalized = fsPath.replace(/\\/g, "/").toLowerCase();
  for (const seg of IGNORED_SEGMENTS) {
    if (normalized.includes(seg) || normalized.endsWith(seg.slice(0, -1))) {
      return true;
    }
  }
  return IGNORED_SUFFIXES.some((suf) => normalized.endsWith(suf));
}

export interface WatchIndexCallbacks {
  runIndex: () => Promise<unknown>;
  onComplete?: (result: unknown) => void | Promise<void>;
  onError?: (err: unknown) => void;
}

/**
 * Coalesces bursts of workspace edits into sequential non-overlapping `index.run` executions.
 */
export class IndexWatchCoordinator {
  private timer: ReturnType<typeof setTimeout> | null = null;
  private inFlight = false;
  private queuedWhileRunning = false;
  private disposed = false;

  constructor(
    private readonly debounceMs: number,
    private readonly callbacks: WatchIndexCallbacks,
  ) {}

  notifyChange(fsPath: string): boolean {
    if (this.disposed || shouldIgnoreWatchPath(fsPath)) {
      return false;
    }
    if (this.timer !== null) {
      clearTimeout(this.timer);
    }
    this.timer = setTimeout(() => {
      this.timer = null;
      void this.trigger();
    }, Math.max(50, this.debounceMs));
    return true;
  }

  private async trigger(): Promise<void> {
    if (this.disposed) return;
    if (this.inFlight) {
      this.queuedWhileRunning = true;
      return;
    }
    this.inFlight = true;
    try {
      const res = await this.callbacks.runIndex();
      if (!this.disposed) {
        await this.callbacks.onComplete?.(res);
      }
    } catch (err) {
      if (!this.disposed) {
        this.callbacks.onError?.(err);
      }
    } finally {
      this.inFlight = false;
      if (this.queuedWhileRunning && !this.disposed) {
        this.queuedWhileRunning = false;
        void this.trigger();
      }
    }
  }

  dispose(): void {
    this.disposed = true;
    if (this.timer !== null) {
      clearTimeout(this.timer);
      this.timer = null;
    }
  }
}
