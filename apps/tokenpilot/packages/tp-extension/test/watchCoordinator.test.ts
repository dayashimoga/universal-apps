import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { IndexWatchCoordinator, shouldIgnoreWatchPath } from "../src/watchCoordinator.js";

describe("IndexWatchCoordinator & shouldIgnoreWatchPath", () => {
  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it("ignores build, VCS, sqlite, and package artifacts", () => {
    expect(shouldIgnoreWatchPath("H:\\repo\\.git\\index")).toBe(true);
    expect(shouldIgnoreWatchPath("/work/proj/.tokenpilot/index.db-wal")).toBe(true);
    expect(shouldIgnoreWatchPath("/work/proj/node_modules/pkg/index.js")).toBe(true);
    expect(shouldIgnoreWatchPath("/work/proj/crates/target/debug/tokenpilot")).toBe(true);
    expect(shouldIgnoreWatchPath("/work/proj/packages/tp-extension/tokenpilot.vsix")).toBe(true);

    expect(shouldIgnoreWatchPath("H:\\repo\\src\\main.rs")).toBe(false);
    expect(shouldIgnoreWatchPath("/work/proj/packages/tp-webview/src/App.svelte")).toBe(false);
  });

  it("debounces bursts and chains overlapping runs sequentially", async () => {
    let resolveFirst!: (v: unknown) => void;
    const runs: number[] = [];
    let callIdx = 0;

    const coord = new IndexWatchCoordinator(200, {
      runIndex: () => {
        const idx = ++callIdx;
        runs.push(idx);
        if (idx === 1) {
          return new Promise((r) => {
            resolveFirst = r;
          });
        }
        return Promise.resolve({ files_indexed: 1 });
      },
      onComplete: () => {},
    });

    expect(coord.notifyChange("/repo/.git/HEAD")).toBe(false);
    expect(coord.notifyChange("/repo/src/a.rs")).toBe(true);
    expect(coord.notifyChange("/repo/src/b.rs")).toBe(true);

    // Burst before 200ms debounce should fire only once
    await vi.advanceTimersByTimeAsync(210);
    expect(runs).toEqual([1]);

    // Trigger another edit while run #1 is still in flight
    expect(coord.notifyChange("/repo/src/c.rs")).toBe(true);
    await vi.advanceTimersByTimeAsync(210);
    expect(runs).toEqual([1]);

    resolveFirst({ files_indexed: 2 });
    await vi.advanceTimersByTimeAsync(0);
    expect(runs).toEqual([1, 2]);

    coord.dispose();
    expect(coord.notifyChange("/repo/src/d.rs")).toBe(false);
  });
});
