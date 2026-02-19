use linda_rust::TupleSpace;
use std::env;
use std::io::{BufRead, BufReader, Write};
use std::net::{TcpListener, TcpStream};
use std::sync::Arc;
use std::thread;

fn main() {
    let port = env::var("LINDA_PORT").unwrap_or_else(|_| "55003".to_string());
    let listener = match TcpListener::bind(format!("0.0.0.0:{}", port)) {
        Ok(v) => v,
        Err(e) => {
            eprintln!("listen error: {}", e);
            std::process::exit(1);
        }
    };

    let ts = Arc::new(TupleSpace::new());

    for stream in listener.incoming() {
        match stream {
            Ok(stream) => {
                let ts_ref = Arc::clone(&ts);
                thread::spawn(move || handle_client(stream, ts_ref));
            }
            Err(e) => eprintln!("accept error: {}", e),
        }
    }
}

fn handle_client(stream: TcpStream, ts: Arc<TupleSpace>) {
    let reader_stream = match stream.try_clone() {
        Ok(s) => s,
        Err(_) => return,
    };

    let mut reader = BufReader::new(reader_stream);
    let mut writer = stream;

    loop {
        let mut line = String::new();
        let n = match reader.read_line(&mut line) {
            Ok(n) => n,
            Err(_) => return,
        };
        if n == 0 {
            return;
        }

        while line.ends_with('\n') || line.ends_with('\r') {
            line.pop();
        }

        let response = handle_command(&ts, &line);
        if writer.write_all(format!("{}\n", response).as_bytes()).is_err() {
            return;
        }
    }
}

fn handle_command(ts: &TupleSpace, line: &str) -> String {
    if let Some(rest) = line.strip_prefix("WR ") {
        let mut parts = rest.splitn(2, ' ');
        let key = match parts.next() {
            Some(v) if !v.is_empty() => v,
            _ => return "ERROR".to_string(),
        };
        let value = match parts.next() {
            Some(v) if !v.is_empty() => v,
            _ => return "ERROR".to_string(),
        };
        ts.wr(key.to_string(), value.to_string());
        return "OK".to_string();
    }

    let parts: Vec<&str> = line.split_whitespace().collect();
    if parts.is_empty() {
        return "ERROR".to_string();
    }

    match parts[0] {
        "RD" if parts.len() == 2 => format!("OK {}", ts.rd(parts[1])),
        "IN" if parts.len() == 2 => format!("OK {}", ts.in_(parts[1])),
        "EX" if parts.len() == 4 => {
            let svc_id: i32 = match parts[3].parse() {
                Ok(v) => v,
                Err(_) => return "ERROR".to_string(),
            };
            if ts.ex(parts[1], parts[2], svc_id) {
                "OK".to_string()
            } else {
                "NO-SERVICE".to_string()
            }
        }
        _ => "ERROR".to_string(),
    }
}
