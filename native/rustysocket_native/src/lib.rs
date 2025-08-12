use rust_socketio::{client::Client, ClientBuilder, Event, Payload, TransportType};
use rustler::{types::binary::OwnedBinary, Atom, Encoder, Env, NifResult, ResourceArc, Term};
use std::collections::VecDeque;
use std::sync::Mutex;

mod atoms {
    rustler::atoms! {
        ok,
        error,
        rusty_socket,
        not_connected
    }
}

struct ClientResource {
    client: Mutex<Option<Client>>,
    // simple queue for events if we don't send directly to a pid
    queue: Mutex<VecDeque<(String, Vec<u8>)>>,
}

rustler::init!("Elixir.RustySocket.Native", load = load);

fn load(env: Env, _info: Term) -> bool {
    rustler::resource!(ClientResource, env);
    true
}

#[rustler::nif]
fn new_client(_owner: Term) -> NifResult<(Atom, ResourceArc<ClientResource>)> {
    let res = ResourceArc::new(ClientResource {
        client: Mutex::new(None),
        queue: Mutex::new(VecDeque::new()),
    });
    Ok((atoms::ok(), res))
}

#[rustler::nif]
fn connect(res: ResourceArc<ClientResource>, mut url: String, opts_bin: Vec<u8>) -> NifResult<Atom> {
    // best-effort: decode opts binary as Erlang term with map %{path: <<...>>}
    if !opts_bin.is_empty() {
        // very limited - only attempts to parse a plain UTF-8 path from the bytes if present
        // Future: proper term decoding via rustler or an erlang term format parser
        if let Ok(s) = std::str::from_utf8(&opts_bin) {
            if s.contains("/wrp/") && !url.contains("/wrp/") {
                // crude fallback: concatenate path if looks like a path
                if let Some(path_start) = s.find("/wrp/") {
                    let path = &s[path_start..].split(['\0','\n']).next().unwrap_or("");
                    if let Ok(mut uri) = url::Url::parse(&url) {
                        uri.set_path(path);
                        url = uri.to_string();
                    }
                }
            }
        }
    }
    let mut builder = ClientBuilder::new(url).transport_type(TransportType::Websocket);

    // Forward all custom/message events
    let res_for_any = res.clone();
    builder = builder.on_any(move |event, payload, _| {
        let event_str: String = event.into();
        let payload_bytes: Vec<u8> = match payload {
            Payload::Binary(b) => b.to_vec(),
            Payload::Text(values) => serde_json::to_vec(&values).unwrap_or_default(),
            #[allow(deprecated)]
            Payload::String(s) => s.into_bytes(),
        };

        send_to_owner_or_queue(&res_for_any, event_str, payload_bytes);
    });

    // Forward lifecycle events
    let res_on_connect = res.clone();
    builder = builder.on(Event::Connect, move |_, _| {
        send_to_owner_or_queue(&res_on_connect, "connect".to_string(), Vec::new());
    });

    let res_on_close = res.clone();
    builder = builder.on(Event::Close, move |_, _| {
        send_to_owner_or_queue(&res_on_close, "disconnect".to_string(), Vec::new());
    });

    let res_on_error = res.clone();
    builder = builder.on("error", move |payload, _| {
        let payload_bytes: Vec<u8> = match payload {
            Payload::Binary(b) => b.to_vec(),
            Payload::Text(values) => serde_json::to_vec(&values).unwrap_or_default(),
            #[allow(deprecated)]
            Payload::String(s) => s.into_bytes(),
        };
        send_to_owner_or_queue(&res_on_error, "connect_error".to_string(), payload_bytes);
    });

    let client = builder
        .connect()
        .map_err(|e| rustler::Error::Term(Box::new(format!("connect error: {e}"))))?;

    let mut guard = res.client.lock().unwrap();
    *guard = Some(client);
    Ok(atoms::ok())
}

#[rustler::nif]
fn emit(res: ResourceArc<ClientResource>, event: String, payload_bin: Vec<u8>) -> NifResult<Atom> {
    let payload = Payload::from(payload_bin);
    let guard = res.client.lock().unwrap();
    if let Some(client) = guard.as_ref() {
        client
            .emit(event, payload)
            .map_err(|e| rustler::Error::Term(Box::new(format!("emit error: {e}"))))?;
        Ok(atoms::ok())
    } else {
        Ok(atoms::not_connected())
    }
}

#[rustler::nif]
fn disconnect(res: ResourceArc<ClientResource>) -> NifResult<Atom> {
    let mut guard = res.client.lock().unwrap();
    if let Some(client) = guard.as_ref() {
        client
            .disconnect()
            .map_err(|e| rustler::Error::Term(Box::new(format!("disconnect error: {e}"))))?;
    }
    *guard = None;
    Ok(atoms::ok())
}

#[rustler::nif]
fn poll<'a>(env: Env<'a>, res: ResourceArc<ClientResource>) -> NifResult<Term<'a>> {
    let mut q = res.queue.lock().unwrap();
    if let Some((event, data)) = q.pop_front() {
        // return {:ok, event, payload_bin}
        let mut bin = OwnedBinary::new(data.len()).unwrap();
        bin.as_mut_slice().copy_from_slice(&data);
        let bin_term = bin.release(env);
        Ok((atoms::ok(), event.encode(env), bin_term).encode(env))
    } else {
        Ok(atoms::ok().encode(env))
    }
}

fn send_to_owner_or_queue(res: &ResourceArc<ClientResource>, event: String, payload_bytes: Vec<u8>) {
    // Queue-based delivery (polled by Elixir)
    if let Ok(mut q) = res.queue.lock() {
        q.push_back((event, payload_bytes));
    }
}
