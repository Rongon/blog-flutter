// reload-client.mjs —— 通过命名管道给 dev-run.ps1 发指令
// 用法: node tools/reload-client.mjs reload|restart
import net from 'node:net';

const cmd = (process.argv[2] || 'reload').trim();
const pipe = '\\\\.\\pipe\\dsh-flutter-ctl';

const sock = net.connect(pipe);
let done = false;

sock.on('connect', () => {
  sock.write(cmd + '\n', () => {
    setTimeout(() => { done = true; sock.end(); }, 120);
  });
});

sock.on('error', (e) => {
  console.error('连接失败:', e.code || e.message);
  process.exit(1);
});

sock.on('close', () => {
  if (done) console.log('已发送:', cmd);
});

setTimeout(() => { if (!done) { console.error('超时'); process.exit(2); } }, 3000);
