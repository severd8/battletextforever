// Keeps one "board: <column>" label on each BattleText Forever issue and pull request, matching its Status
// column on the project board (https://github.com/users/severd8/projects/1). The board also
// holds issues from other repos; those are left alone.
// readItems(graphql) reads the board (a token that can see it); sync(...) sets the labels from
// what it read, with the workflow's own token, so label changes show as github-actions.

const PROJECT_ID = 'PVT_kwHOAqZIP84BlPI4';
const PREFIX = 'board: ';
const COLORS = ['d93f0b', 'fbca04', '0e8a16', '1d76db', '5319e7', 'b60205', 'c5def5', 'bfdadc', 'ededed'];

function labelFor(status) {
  return status ? (PREFIX + status).slice(0, 50) : null;
}

async function readItems(readBoard) {
  const items = [];
  let options = [];
  let cursor = null;
  do {
    const { node } = await readBoard(`
      query($p: ID!, $c: String) { node(id: $p) { ... on ProjectV2 {
        field(name: "Status") { ... on ProjectV2SingleSelectField { options { name } } }
        items(first: 100, after: $c) {
          pageInfo { hasNextPage endCursor }
          nodes {
            fieldValueByName(name: "Status") { ... on ProjectV2ItemFieldSingleSelectValue { name } }
            content {
              ... on Issue { number
                repository { name owner { login } }
                labels(first: 50) { nodes { name } } }
              ... on PullRequest { number
                repository { name owner { login } }
                labels(first: 50) { nodes { name } } } }
          } } } } }`, { p: PROJECT_ID, c: cursor });
    options = node.field.options.map(o => o.name);
    for (const item of node.items.nodes) items.push(item);
    cursor = node.items.pageInfo.hasNextPage ? node.items.pageInfo.endCursor : null;
  } while (cursor);
  return { options, items };
}

async function sync({ board, github, owner, repo, log = () => {} }) {
  const { options, items } = board;

  // One label per column, made the first time it's needed
  const existing = new Set();
  for (let page = 1; ; page++) {
    const { data } = await github.rest.issues.listLabelsForRepo({ owner, repo, per_page: 100, page });
    data.forEach(l => existing.add(l.name));
    if (data.length < 100) break;
  }
  for (const [i, name] of options.entries()) {
    const label = labelFor(name);
    if (existing.has(label)) continue;
    await github.rest.issues.createLabel({ owner, repo, name: label, color: COLORS[i % COLORS.length],
      description: `On the board in "${name}" (set by the board sync)` });
    existing.add(label);
    log(`Made label ${label}`);
  }

  let changed = 0;
  for (const item of items) {
    const issue = item.content;
    if (!issue?.number || !issue.repository) continue;
    if (issue.repository.owner.login.toLowerCase() !== owner.toLowerCase()
      || issue.repository.name.toLowerCase() !== repo.toLowerCase()) continue;

    const want = labelFor(item.fieldValueByName?.name);
    const have = issue.labels.nodes.map(l => l.name).filter(n => n.startsWith(PREFIX));
    for (const name of have) {
      if (name === want) continue;
      await github.rest.issues.removeLabel({ owner, repo, issue_number: issue.number, name });
      changed++;
    }
    if (want && !have.includes(want)) {
      await github.rest.issues.addLabels({ owner, repo, issue_number: issue.number, labels: [want] });
      changed++;
    }
    if (have.length !== (want && have.includes(want) ? 1 : 0) || (want && !have.includes(want))) {
      log(`#${issue.number}: ${want || '(no column)'}`);
    }
  }
  log(`${changed} label change(s)`);
  return changed;
}

module.exports = { readItems, sync, labelFor, PREFIX };
