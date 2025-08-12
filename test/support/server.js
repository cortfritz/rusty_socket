// Minimal Socket.IO test server for RustySocket integration tests
const { createServer } = require('http');
const { Server } = require('socket.io');

const httpServer = createServer();

function wire(io, label) {
  io.on('connection', (socket) => {
    console.log(`[RSI-SERVER] ${label}: connected`);
    socket.on('msg', (payload) => {
      console.log(`[RSI-SERVER] ${label}: msg`, payload);
      // Echo message back; client can assert receipt
      socket.emit('msg', payload);
      // Emit an ack event to simulate ack
      socket.emit('msg_ack', { ok: true });
    });

    socket.on('kick', () => {
      console.log(`[RSI-SERVER] ${label}: kicking client`);
      // Disconnect this client from server side
      socket.disconnect(true);
    });

    socket.on('bin', (payload) => {
      const buf = Buffer.isBuffer(payload) ? payload : Buffer.from(payload || []);
      socket.emit('bin', buf);
    });
    socket.on('disconnect', (reason) => {
      console.log(`[RSI-SERVER] ${label}: disconnect ${reason}`);
    });
  });
}

// Websocket-only namespaces at custom paths
const ioWs = new Server(httpServer, { path: '/wrp/edit/ws', transports: ['websocket'] });
const ioYjs = new Server(httpServer, { path: '/wrp/edit/yjsws', transports: ['websocket'] });

wire(ioWs, 'ws');
wire(ioYjs, 'yjsws');

const port = process.env.PORT || 4200;
httpServer.listen(port, () => console.log(`[RSI-SERVER] listening on ${port}`));


