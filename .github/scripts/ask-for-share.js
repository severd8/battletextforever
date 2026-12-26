// When an issue is opened, asks the player for what's missing, once:
// - a bug report with no /btf share in it (and no Lua error pasted): asks for a share;
// - any issue whose share was recorded on another Combat Log filter than "My actions": asks for a
//   new share on My actions. A share whose filter is unknown ("?") gets nothing.
// Feature requests and issues by the author get nothing. Only one comment per issue.
const zlib = require('zlib');

const AUTHOR = 'severd8';
const SHARE = /!BattleText:(\d+)!([\s\S]*?)!End:BattleText:\1!/g;
const MARK = '<!-- btf-ask-for-share -->';
const NOTE = '\n\n_This is an automatic message._\n' + MARK;

// The text of each share in body (null for one that can't be unpacked)
function unpackShares(body) {
  const out = [];
  for (const m of (body || '').matchAll(SHARE)) {
    const data = m[2].replace(/[^A-Za-z0-9+/=]/g, '');
    try {
      out.push(zlib.inflateSync(Buffer.from(data, 'base64')).toString('utf8'));
    } catch (e) {
      out.push(null);
    }
  }
  return out;
}

// The Combat Log filter a share's header names, or null when it doesn't say
function shareFilter(text) {
  const m = /^# Combat Log filter: (.*)$/m.exec(text || '');
  const f = m && m[1].trim();
  return f && f !== '?' ? f : null;
}

// The form's "Error message" answer, if the player filled it in
function errorText(body) {
  const m = /### Error message\s*\n([\s\S]*?)(?=\n### |$)/.exec(body || '');
  const t = m ? m[1].replace(/```\w*/g, '').trim() : '';
  return t && t !== '_No response_' ? t : '';
}

const ASK_SHARE = `Thanks for the report! To track this down I need to see what the game sent during the fight. Could you add a share?

1. Set your Combat Log tab to **My actions** (the buttons at the top of the Combat Log tab).
2. Play until it happens again.
3. Type \`/btf share\`, click **OK**, press Ctrl+C and paste it in a comment here.`;

const askFilter = filter => `Thanks for the share! It was recorded with the Combat Log set to "${filter}", so it only has lines about hits on you and none about your own attacks. That leaves nothing in it to check.

Could you set the Combat Log tab to **My actions** (the buttons at the top of the Combat Log tab), play a bit, then type \`/btf share\` again and paste the new one in a comment here?`;

// The comment for an issue, or null for none
function commentFor(issue) {
  if (!issue || issue.pull_request) return null;
  if ((issue.user?.login || '').toLowerCase() === AUTHOR) return null;
  const labels = (issue.labels || []).map(l => (typeof l === 'string' ? l : l.name));
  if (labels.includes('enhancement')) return null;
  const shares = unpackShares(issue.body);
  for (const text of shares) {
    const filter = shareFilter(text);
    if (filter && filter !== 'My actions') return askFilter(filter) + NOTE;
  }
  const isBug = labels.includes('bug') || /^\[Bug\]/i.test(issue.title || '');
  if (isBug && shares.length === 0 && !errorText(issue.body)) return ASK_SHARE + NOTE;
  return null;
}

async function run({ github, owner, repo, issue, log = () => {} }) {
  const body = commentFor(issue);
  if (!body) return false;
  const { data } = await github.rest.issues.listComments({ owner, repo, issue_number: issue.number, per_page: 100 });
  if (data.some(c => (c.body || '').includes(MARK))) return false;
  await github.rest.issues.createComment({ owner, repo, issue_number: issue.number, body });
  log(`Asked on #${issue.number}`);
  return true;
}

module.exports = { run, commentFor, unpackShares, shareFilter, errorText, MARK };
