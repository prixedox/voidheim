// A connection between the host and one guest: a WebRTC data channel, set up by trading two codes by hand
// (or later through a signalling worker). The guest makes a join code, the host turns it into a reply code,
// the guest enters the reply, and the channel opens. Codes are the session description, deflated and
// base64url-encoded; ICE gathering completes before a code is shown, so one code each way is enough.

/**
 * STUN finds each side's public address so players on different networks can connect. It learns only that
 * address; game traffic goes directly between the players.
 */
const ICE_SERVERS: RTCIceServer[] = [{ urls: 'stun:stun.l.google.com:19302' }];
/** Gathering normally finishes in well under a second; past this, the candidates found so far go out. */
const GATHER_TIMEOUT_MS = 4000;

export interface Link {
  send(text: string): void;
  /** Set by the owner; called for every message that arrives. */
  onMessage: (text: string) => void;
  /** Called once when the channel closes, from either side. */
  onClose: () => void;
  close(): void;
}

async function deflate(text: string): Promise<string> {
  const stream = new Blob([text]).stream().pipeThrough(new CompressionStream('deflate-raw'));
  const bytes = new Uint8Array(await new Response(stream).arrayBuffer());
  let s = '';
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function inflate(code: string): Promise<string> {
  const b64 = code.trim().replace(/-/g, '+').replace(/_/g, '/');
  let bin: string;
  try {
    bin = atob(b64);
  } catch {
    throw new Error('That code is not a valid Outhold code: check it was copied whole.');
  }
  const bytes = Uint8Array.from(bin, (c) => c.charCodeAt(0));
  try {
    const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('deflate-raw'));
    return await new Response(stream).text();
  } catch {
    throw new Error('That code is damaged: check it was copied whole.');
  }
}

/** This side's description once ICE gathering is done (or has had its time), as a code. */
async function describe(pc: RTCPeerConnection, expected: RTCSdpType): Promise<string> {
  if (pc.iceGatheringState !== 'complete') {
    await new Promise<void>((done) => {
      const timer = setTimeout(done, GATHER_TIMEOUT_MS);
      pc.addEventListener('icegatheringstatechange', () => {
        if (pc.iceGatheringState === 'complete') {
          clearTimeout(timer);
          done();
        }
      });
    });
  }
  const d = pc.localDescription;
  if (!d || d.type !== expected) throw new Error(`WebRTC produced no ${expected}`);
  return deflate(JSON.stringify({ type: d.type, sdp: d.sdp }));
}

async function readCode(code: string, expected: RTCSdpType): Promise<RTCSessionDescriptionInit> {
  let v: unknown;
  try {
    v = JSON.parse(await inflate(code));
  } catch (err) {
    throw new Error(err instanceof SyntaxError ? 'That code is damaged: check it was copied whole.' : (err as Error).message);
  }
  const o = v as { type?: unknown; sdp?: unknown };
  if (o?.type !== expected || typeof o.sdp !== 'string') {
    throw new Error(expected === 'offer' ? 'That is not a join code. The guest makes the join code.' : 'That is not a reply code. The host makes the reply code.');
  }
  return { type: expected, sdp: o.sdp };
}

/** Wrap an open-to-be channel; resolves once it's open. */
function wrap(pc: RTCPeerConnection, channel: RTCDataChannel): Promise<Link> {
  return new Promise((resolve, reject) => {
    let closed = false;
    const link: Link = {
      send: (text) => {
        if (channel.readyState !== 'open') throw new Error(`Can't send: the connection is ${channel.readyState}`);
        channel.send(text);
      },
      onMessage: () => undefined,
      onClose: () => undefined,
      close: () => {
        channel.close();
        pc.close();
      },
    };
    const finish = () => {
      if (closed) return;
      closed = true;
      link.onClose();
    };
    channel.addEventListener('open', () => resolve(link));
    channel.addEventListener('message', (e) => link.onMessage(String(e.data)));
    channel.addEventListener('close', finish);
    pc.addEventListener('connectionstatechange', () => {
      if (pc.connectionState === 'failed') {
        reject(new Error('Could not connect. Both players may be behind strict networks; try from the same network.'));
        finish();
      }
      if (pc.connectionState === 'closed') finish();
    });
  });
}

/** Guest side: a join code for the host, and a way to finish with the host's reply code. */
export async function startJoin(): Promise<{ code: string; finish: (reply: string) => Promise<Link> }> {
  const pc = new RTCPeerConnection({ iceServers: ICE_SERVERS });
  const channel = pc.createDataChannel('outhold', { ordered: true });
  const opened = wrap(pc, channel);
  await pc.setLocalDescription(await pc.createOffer());
  const code = await describe(pc, 'offer');
  return {
    code,
    finish: async (reply) => {
      await pc.setRemoteDescription(await readCode(reply, 'answer'));
      return opened;
    },
  };
}

/** Host side: turn a guest's join code into a reply code; `link` resolves when the guest connects. */
export async function acceptJoin(join: string): Promise<{ code: string; link: Promise<Link> }> {
  const offer = await readCode(join, 'offer');
  const pc = new RTCPeerConnection({ iceServers: ICE_SERVERS });
  const link = new Promise<Link>((resolve, reject) => {
    pc.addEventListener('datachannel', (e) => wrap(pc, e.channel).then(resolve, reject));
  });
  await pc.setRemoteDescription(offer);
  await pc.setLocalDescription(await pc.createAnswer());
  return { code: await describe(pc, 'answer'), link };
}
