//! Local HTTP + WebSocket JSON-RPC server bridging TokenPilot Webview/CLI clients to `tp-core`.

use axum::extract::ws::{Message, WebSocket, WebSocketUpgrade};
use axum::extract::{Path as AxumPath, State};
use axum::http::{header, HeaderMap, HeaderValue, StatusCode};
use axum::response::{Html, IntoResponse, Response};
use axum::routing::{any, get, post};
use axum::Router;
use serde::Serialize;
use std::net::SocketAddr;
use std::path::{Component, Path, PathBuf};
use std::sync::Arc;
use tokio::net::TcpListener;
use tokio::sync::Mutex;
use tp_core::store::IndexStore;
use tp_core::{handle_rpc_line, CoreConfig, CORE_VERSION, PROTOCOL_VERSION};

#[derive(Clone)]
pub struct ServerState {
    pub cfg: Arc<CoreConfig>,
    pub static_dir: Option<PathBuf>,
    pub rpc_lock: Arc<Mutex<()>>,
}

#[derive(Debug, Clone)]
pub struct ServeOptions {
    pub host: String,
    pub port: u16,
    pub static_dir: Option<PathBuf>,
    pub auto_index: bool,
}

#[derive(Debug, Serialize)]
struct HealthBody {
    status: &'static str,
    mode: &'static str,
    core_version: &'static str,
    protocol_version: &'static str,
    local_only: bool,
    workspace_root: String,
    static_dir_found: bool,
}

pub fn is_loopback_host(host: &str) -> bool {
    matches!(host, "127.0.0.1" | "localhost" | "::1" | "[::1]")
}

/// Auto-locate compiled `tp-webview/dist` when `--static-dir` is omitted.
pub fn resolve_static_dir(explicit: Option<&Path>, workspace: &Path) -> Option<PathBuf> {
    if let Some(dir) = explicit {
        return dir.is_dir().then(|| dir.to_path_buf());
    }
    let mut candidates = vec![
        workspace.join("packages/tp-webview/dist"),
        workspace.join("apps/tokenpilot/packages/tp-webview/dist"),
        PathBuf::from("packages/tp-webview/dist"),
        PathBuf::from("apps/tokenpilot/packages/tp-webview/dist"),
    ];
    if let Ok(exe) = std::env::current_exe() {
        if let Some(parent) = exe.parent() {
            candidates.push(parent.join("../packages/tp-webview/dist"));
            candidates.push(parent.join("../../packages/tp-webview/dist"));
            candidates.push(parent.join("../../../packages/tp-webview/dist"));
        }
    }
    candidates.into_iter().find(|p| p.join("index.html").is_file())
}

fn cors_headers() -> HeaderMap {
    let mut headers = HeaderMap::new();
    headers.insert(header::ACCESS_CONTROL_ALLOW_ORIGIN, HeaderValue::from_static("*"));
    headers.insert(
        header::ACCESS_CONTROL_ALLOW_METHODS,
        HeaderValue::from_static("GET, POST, OPTIONS"),
    );
    headers.insert(
        header::ACCESS_CONTROL_ALLOW_HEADERS,
        HeaderValue::from_static("Content-Type"),
    );
    headers
}

fn content_type_for(path: &Path) -> &'static str {
    match path.extension().and_then(|e| e.to_str()).unwrap_or("") {
        "html" => "text/html; charset=utf-8",
        "js" | "mjs" => "application/javascript; charset=utf-8",
        "css" => "text/css; charset=utf-8",
        "json" => "application/json; charset=utf-8",
        "svg" => "image/svg+xml",
        "png" => "image/png",
        "ico" => "image/x-icon",
        "woff2" => "font/woff2",
        "wasm" => "application/wasm",
        _ => "application/octet-stream",
    }
}

async fn eval_rpc(state: &ServerState, line: String) -> String {
    let _guard = state.rpc_lock.lock().await;
    let cfg = Arc::clone(&state.cfg);
    tokio::task::spawn_blocking(move || {
        let resp = handle_rpc_line(line.trim(), &cfg);
        serde_json::to_string(&resp).unwrap_or_else(|e| {
            format!(r#"{{"jsonrpc":"2.0","id":null,"error":{{"code":-32603,"message":"{e}"}}}}"#)
        })
    })
    .await
    .unwrap_or_else(|e| {
        format!(r#"{{"jsonrpc":"2.0","id":null,"error":{{"code":-32603,"message":"worker error: {e}"}}}}"#)
    })
}

async fn health_handler(State(state): State<ServerState>) -> impl IntoResponse {
    let body = HealthBody {
        status: "ok",
        mode: "daemon",
        core_version: CORE_VERSION,
        protocol_version: PROTOCOL_VERSION,
        local_only: state.cfg.local_only,
        workspace_root: state.cfg.workspace_root.to_string_lossy().into_owned(),
        static_dir_found: state.static_dir.is_some(),
    };
    let json = serde_json::to_string(&body).unwrap_or_else(|_| "{}".into());
    (
        StatusCode::OK,
        cors_headers(),
        [(header::CONTENT_TYPE, "application/json; charset=utf-8")],
        json,
    )
}

async fn rpc_post_handler(
    State(state): State<ServerState>,
    body: String,
) -> impl IntoResponse {
    let reply = eval_rpc(&state, body).await;
    (
        StatusCode::OK,
        cors_headers(),
        [(header::CONTENT_TYPE, "application/json; charset=utf-8")],
        reply,
    )
}

async fn options_handler() -> impl IntoResponse {
    (StatusCode::NO_CONTENT, cors_headers())
}

async fn rpc_ws_handler(
    State(state): State<ServerState>,
    ws: WebSocketUpgrade,
) -> Response {
    ws.on_upgrade(move |socket| handle_ws(socket, state))
}

async fn handle_ws(mut socket: WebSocket, state: ServerState) {
    while let Some(Ok(msg)) = socket.recv().await {
        match msg {
            Message::Text(txt) => {
                let reply = eval_rpc(&state, txt.to_string()).await;
                if socket.send(Message::Text(reply.into())).await.is_err() {
                    break;
                }
            }
            Message::Close(_) => break,
            _ => {}
        }
    }
}

fn safe_resolve_asset(root: &Path, req_path: &str) -> Option<PathBuf> {
    let clean = req_path.trim_start_matches('/');
    let rel = if clean.is_empty() { "index.html" } else { clean };
    let rel_path = Path::new(rel);
    if rel_path
        .components()
        .any(|c| matches!(c, Component::ParentDir | Component::RootDir | Component::Prefix(_)))
    {
        return None;
    }
    let root_canon = std::fs::canonicalize(root).ok()?;
    let target = root_canon.join(rel_path);
    if target.is_file() {
        let target_canon = std::fs::canonicalize(&target).ok()?;
        return target_canon.starts_with(&root_canon).then_some(target_canon);
    }
    // SPA fallback only for non-file-extension navigation paths
    if !rel.contains('.') {
        let index = root_canon.join("index.html");
        if index.is_file() {
            return Some(index);
        }
    }
    None
}

async fn serve_index(State(state): State<ServerState>) -> Response {
    serve_asset_path(&state, "index.html")
}

async fn serve_path(
    State(state): State<ServerState>,
    AxumPath(path): AxumPath<String>,
) -> Response {
    serve_asset_path(&state, &path)
}

fn serve_asset_path(state: &ServerState, req_path: &str) -> Response {
    let Some(root) = state.static_dir.as_deref() else {
        return (
            StatusCode::OK,
            Html(
                "<!doctype html><html><body style='background:#0b0f19;color:#e5e7eb;font-family:sans-serif;padding:2rem'><h1>TokenPilot Daemon Running</h1><p>JSON-RPC active on <code>POST /rpc</code> and <code>ws://.../rpc</code>. Pass <code>--static-dir packages/tp-webview/dist</code> to serve the web UI.</p></body></html>",
            ),
        )
            .into_response();
    };
    let Some(file_path) = safe_resolve_asset(root, req_path) else {
        return (StatusCode::NOT_FOUND, "Asset not found").into_response();
    };
    match std::fs::read(&file_path) {
        Ok(bytes) => (
            StatusCode::OK,
            [(header::CONTENT_TYPE, content_type_for(&file_path))],
            bytes,
        )
            .into_response(),
        Err(_) => (StatusCode::INTERNAL_SERVER_ERROR, "Failed to read asset").into_response(),
    }
}

pub fn build_router(state: ServerState) -> Router {
    Router::new()
        .route("/api/health", get(health_handler).options(options_handler))
        .route("/rpc", post(rpc_post_handler).get(rpc_ws_handler).options(options_handler))
        .route("/rpc/{*rest}", any(options_handler))
        .route("/", get(serve_index))
        .route("/{*path}", get(serve_path))
        .with_state(state)
}

pub fn prepare_serve(cfg: CoreConfig, opts: &ServeOptions) -> Result<(SocketAddr, ServerState), String> {
    if !is_loopback_host(&opts.host) && cfg.local_only {
        return Err(format!(
            "Refusing non-loopback bind `{}` while local_only=true; pass --allow-remote to override",
            opts.host
        ));
    }
    if opts.auto_index {
        IndexStore::open(cfg.db_path())
            .and_then(|mut s| s.index_workspace(&cfg.workspace_root))
            .map_err(|e| format!("initial workspace index failed: {e}"))?;
    }
    let resolved_static = resolve_static_dir(opts.static_dir.as_deref(), &cfg.workspace_root);
    let addr: SocketAddr = format!("{}:{}", opts.host, opts.port)
        .parse()
        .map_err(|e| format!("invalid bind address {}:{}: {e}", opts.host, opts.port))?;
    let state = ServerState {
        cfg: Arc::new(cfg),
        static_dir: resolved_static,
        rpc_lock: Arc::new(Mutex::new(())),
    };
    Ok((addr, state))
}

pub fn run_serve(cfg: CoreConfig, opts: ServeOptions) -> Result<(), String> {
    let (addr, state) = prepare_serve(cfg, &opts)?;

    let rt = tokio::runtime::Builder::new_multi_thread()
        .enable_all()
        .build()
        .map_err(|e| format!("failed to start async runtime: {e}"))?;

    rt.block_on(async move {
        let listener = TcpListener::bind(addr)
            .await
            .map_err(|e| format!("failed to bind {addr}: {e}"))?;
        let actual_addr = listener.local_addr().map_err(|e| e.to_string())?;
        println!(
            "TokenPilot daemon listening on http://{} (ws://{}/rpc, static={})",
            actual_addr,
            actual_addr,
            state
                .static_dir
                .as_ref()
                .map(|p| p.display().to_string())
                .unwrap_or_else(|| "none".into())
        );
        axum::serve(listener, build_router(state))
            .await
            .map_err(|e| format!("server error: {e}"))
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use futures_util::{SinkExt, StreamExt};
    use serde_json::Value;
    use tempfile::TempDir;
    use tokio::io::{AsyncReadExt, AsyncWriteExt};

    #[tokio::test]
    async fn http_post_ws_rpc_and_static_assets_work_live() {
        let dir = TempDir::new().expect("tempdir");
        std::fs::write(
            dir.path().join("app.rs"),
            "pub fn live_daemon_fn() -> i32 { 42 }\n",
        )
        .unwrap();
        let dist = dir.path().join("dist");
        std::fs::create_dir_all(&dist).unwrap();
        std::fs::write(dist.join("index.html"), "<html><body>TokenPilot</body></html>").unwrap();

        let cfg = CoreConfig::new(dir.path().to_path_buf(), true).unwrap();
        IndexStore::open(cfg.db_path())
            .unwrap()
            .index_workspace(&cfg.workspace_root)
            .unwrap();

        let state = ServerState {
            cfg: Arc::new(cfg),
            static_dir: Some(dist.clone()),
            rpc_lock: Arc::new(Mutex::new(())),
        };
        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap();
        tokio::spawn(async move {
            let _ = axum::serve(listener, build_router(state)).await;
        });

        // 1. Verify GET / serves static index.html & blocks ../ traversal
        let mut s = tokio::net::TcpStream::connect(addr).await.unwrap();
        s.write_all(b"GET / HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
            .await
            .unwrap();
        let mut buf = Vec::new();
        s.read_to_end(&mut buf).await.unwrap();
        let html_resp = String::from_utf8_lossy(&buf);
        assert!(html_resp.contains("200 OK") && html_resp.contains("TokenPilot"));

        assert!(safe_resolve_asset(&dist, "../app.rs").is_none());
        assert!(safe_resolve_asset(&dist, "index.html").is_some());

        // 2. Verify GET /api/health
        let mut hs = tokio::net::TcpStream::connect(addr).await.unwrap();
        hs.write_all(b"GET /api/health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
            .await
            .unwrap();
        let mut hbuf = Vec::new();
        hs.read_to_end(&mut hbuf).await.unwrap();
        let health_str = String::from_utf8_lossy(&hbuf);
        assert!(health_str.contains(r#""mode":"daemon""#));

        // 3. Verify POST /rpc
        let req_body = r#"{"jsonrpc":"2.0","id":7,"method":"index.status","params":{}}"#;
        let http_post = format!(
            "POST /rpc HTTP/1.1\r\nHost: localhost\r\nContent-Type: application/json\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
            req_body.len(),
            req_body
        );
        let mut ps = tokio::net::TcpStream::connect(addr).await.unwrap();
        ps.write_all(http_post.as_bytes()).await.unwrap();
        let mut pbuf = Vec::new();
        ps.read_to_end(&mut pbuf).await.unwrap();
        let post_str = String::from_utf8_lossy(&pbuf);
        assert!(post_str.contains(r#""files_total":1"#));

        // 4. Verify WebSocket ws://.../rpc live RPC
        let ws_url = format!("ws://{addr}/rpc");
        let (mut ws_stream, _) = tokio_tungstenite::connect_async(&ws_url).await.unwrap();
        ws_stream
            .send(tokio_tungstenite::tungstenite::Message::Text(
                r#"{"jsonrpc":"2.0","id":99,"method":"graph.export","params":{"include_calls":true}}"#.into(),
            ))
            .await
            .unwrap();
        let reply = ws_stream.next().await.unwrap().unwrap();
        let reply_json: Value = serde_json::from_str(&reply.into_text().unwrap()).unwrap();
        assert_eq!(reply_json["id"], 99);
        assert!(reply_json["result"]["stats"]["node_count"].as_u64().unwrap_or(0) >= 2);
        let _ = ws_stream.close(None).await;

        // 5. Verify helper edge paths: OPTIONS CORS, 404 traversal, fallback no-dist HTML, resolve_static_dir, MIME types
        let mut os = tokio::net::TcpStream::connect(addr).await.unwrap();
        os.write_all(b"OPTIONS /rpc HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
            .await
            .unwrap();
        let mut obuf = Vec::new();
        os.read_to_end(&mut obuf).await.unwrap();
        assert!(String::from_utf8_lossy(&obuf).contains("204 No Content"));

        assert_eq!(content_type_for(Path::new("a.html")), "text/html; charset=utf-8");
        assert_eq!(content_type_for(Path::new("app.js")), "application/javascript; charset=utf-8");
        assert_eq!(content_type_for(Path::new("style.css")), "text/css; charset=utf-8");
        assert_eq!(content_type_for(Path::new("d.json")), "application/json; charset=utf-8");
        assert_eq!(content_type_for(Path::new("x.svg")), "image/svg+xml");
        assert_eq!(content_type_for(Path::new("x.png")), "image/png");
        assert_eq!(content_type_for(Path::new("x.ico")), "image/x-icon");
        assert_eq!(content_type_for(Path::new("x.woff2")), "font/woff2");
        assert_eq!(content_type_for(Path::new("x.wasm")), "application/wasm");
        assert_eq!(content_type_for(Path::new("x.bin")), "application/octet-stream");
        assert!(resolve_static_dir(Some(&dist), dir.path()).is_some());
        assert!(resolve_static_dir(None, dir.path()).is_none());

        // SPA fallback + 404 missing asset via HTTP
        let mut spa = tokio::net::TcpStream::connect(addr).await.unwrap();
        spa.write_all(b"GET /graph HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
            .await
            .unwrap();
        let mut spabuf = Vec::new();
        spa.read_to_end(&mut spabuf).await.unwrap();
        assert!(String::from_utf8_lossy(&spabuf).contains("TokenPilot"));

        let mut nf = tokio::net::TcpStream::connect(addr).await.unwrap();
        nf.write_all(b"GET /missing.png HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
            .await
            .unwrap();
        let mut nfbuf = Vec::new();
        nf.read_to_end(&mut nfbuf).await.unwrap();
        assert!(String::from_utf8_lossy(&nfbuf).contains("404 Not Found"));

        let no_static = ServerState {
            cfg: Arc::new(CoreConfig::new(dir.path().to_path_buf(), true).unwrap()),
            static_dir: None,
            rpc_lock: Arc::new(Mutex::new(())),
        };
        let fallback_resp = serve_asset_path(&no_static, "");
        assert_eq!(fallback_resp.status(), StatusCode::OK);

        let prepared = prepare_serve(
            CoreConfig::new(dir.path().to_path_buf(), true).unwrap(),
            &ServeOptions {
                host: "127.0.0.1".into(),
                port: 0,
                static_dir: Some(dist.clone()),
                auto_index: true,
            },
        )
        .expect("prepare ok");
        assert_eq!(prepared.0.port(), 0);
        assert!(prepared.1.static_dir.is_some());
        assert!(prepare_serve(
            CoreConfig::new(dir.path().to_path_buf(), false).unwrap(),
            &ServeOptions {
                host: "not_an_ip".into(),
                port: 4173,
                static_dir: None,
                auto_index: false,
            },
        )
        .is_err());
    }

    #[test]
    fn refuses_non_loopback_when_local_only() {
        let cfg = CoreConfig::new(PathBuf::from("."), true).unwrap();
        let res = run_serve(
            cfg,
            ServeOptions {
                host: "0.0.0.0".into(),
                port: 4173,
                static_dir: None,
                auto_index: false,
            },
        );
        assert!(res.is_err());
    }
}
