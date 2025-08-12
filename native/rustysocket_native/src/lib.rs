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
fn connect(res: ResourceArc<ClientResource>, url: String, _opts_bin: Vec<u8>) -> NifResult<Atom> {
    let mut builder = ClientBuilder::new(url).transport_type(TransportType::Websocket);
    let res_for_any = res.clone();
    builder = builder.on_any(move |event, payload, _| {
        let event_str: String = event.into();
        let payload_bytes: Vec<u8> = match payload {
            Payload::Binary(b) => b.to_vec(),
            Payload::Text(values) => serde_json::to_vec(&values).unwrap_or_default(),
            #[allow(deprecated)]
            Payload::String(s) => s.into_bytes(),
        };

        if let Ok(mut q) = res_for_any.queue.lock() {
            q.push_back((event_str, payload_bytes));
        }
    });

    let client = builder
        .on(Event::Error, |_err, _| {
            // TODO: optionally forward an error event
        })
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
