// Builds and posts the room validation comment for validation-comment.yml.
//
// Everything in `dir` came from a workflow that ran the pull request's code,
// so none of it is trusted: the PR number is checked against the run's head
// commit, and messages only ever appear inside a code block, length-limited,
// where Markdown, mentions and links are inert.

const fs = require('fs')
const path = require('path')

const MARKER = '<!-- mapdb-room-validation -->'
const MAX_ERRORS = 50
const MAX_LINE = 300

function readText (dir, name) {
  const file = path.join(dir, name)
  return fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : null
}

// Plain text safe to place inside a fenced code block.
function clean (value) {
  return String(value ?? '')
    .replace(/[\u0000-\u0008\u000b-\u001f\u007f]/g, '')
    .replace(/\r?\n/g, ' ')
    .slice(0, MAX_LINE)
}

// A fence longer than any run of backticks in the text, so it can't be closed early.
function fence (text) {
  const longest = Math.max(0, ...(text.match(/`+/g) || []).map(s => s.length))
  return '`'.repeat(Math.max(3, longest + 1))
}

// @param changedCount {number|null} null when the run never counted the paths
// @returns {string} the comment body
function buildBody ({ conclusion, changedCount, results, runUrl }) {
  const lines = [MARKER, '## Room validation', '']
  const errors = Array.isArray(results?.errors) ? results.errors : []
  const valid = Number.isInteger(results?.validFiles) ? results.validFiles : 0
  // Only a successful run may report a clean result: a run that failed before
  // counting the paths, or after the changed rooms passed (the whole-map build),
  // says so instead. Problems it did find are still listed below.
  if (conclusion !== 'success' && errors.length === 0) {
    const passed = results ? ` ${valid} changed room(s) passed, but a later step failed.` : ''
    lines.push(`**Validation incomplete** (run ${clean(conclusion || 'unknown')}).${passed} See the [workflow run](${runUrl}).`)
  } else if (changedCount === 0) {
    lines.push('No files under `gs/rooms` or `dr/rooms` changed.')
  } else if (!results) {
    lines.push(`Validation did not produce results (run ${clean(conclusion || 'unknown')}). See the [workflow run](${runUrl}).`)
  } else {
    if (errors.length === 0) {
      lines.push(`Passed: ${valid} changed room(s) are valid.`)
    } else {
      lines.push(`**Failed:** ${errors.length} problem(s); ${valid} changed room(s) passed.`, '')
      const text = errors.slice(0, MAX_ERRORS).map(e => clean(`${e.file}: ${e.error}`)).join('\n')
      const f = fence(text)
      lines.push(f, text, f)
      if (errors.length > MAX_ERRORS) lines.push('', `…and ${errors.length - MAX_ERRORS} more; see the [workflow run](${runUrl}).`)
    }
  }
  lines.push('', '---', '*Checked by [cartographer](https://github.com/elanthia-online/cartographer). Only problems this PR introduces count.*')
  return lines.join('\n')
}

module.exports = async function postValidationComment ({ github, context, core, run, dir }) {
  const number = (readText(dir, 'pr-number') || '').trim()
  if (!/^\d+$/.test(number)) {
    core.setFailed(`artifact has no usable PR number: ${JSON.stringify(number.slice(0, 20))}`)
    return
  }
  const { owner, repo } = context.repo
  const { data: pr } = await github.rest.pulls.get({ owner, repo, pull_number: Number(number) })
  if (pr.head.sha !== run.head_sha) {
    core.info(`PR #${number} head is ${pr.head.sha}, this run checked ${run.head_sha}; not commenting (stale run or mismatched number).`)
    return
  }

  let results = null
  const raw = readText(dir, 'results.json')
  if (raw) {
    try { results = JSON.parse(raw) } catch (e) { core.warning(`results.json is not JSON: ${e.message}`) }
  }
  const countText = (readText(dir, 'changed-count') || '').trim()
  const changedCount = /^\d+$/.test(countText) ? Number(countText) : null
  const body = buildBody({ conclusion: run.conclusion, changedCount, results, runUrl: run.html_url })

  const comments = await github.paginate(github.rest.issues.listComments, { owner, repo, issue_number: pr.number, per_page: 100 })
  const mine = comments.find(c => c.user?.type === 'Bot' && c.body?.startsWith(MARKER))
  // A PR that never touched a rooms tree (docs, CI, release PRs) gets no comment.
  // One that did keeps its comment up to date, so dropping the room changes
  // doesn't leave a stale result behind.
  if (!mine && changedCount === 0 && run.conclusion === 'success') {
    core.info('No room files changed; not commenting.')
    return
  }
  if (mine) {
    await github.rest.issues.updateComment({ owner, repo, comment_id: mine.id, body })
  } else {
    await github.rest.issues.createComment({ owner, repo, issue_number: pr.number, body })
  }
}

module.exports.buildBody = buildBody
module.exports.clean = clean
module.exports.fence = fence
