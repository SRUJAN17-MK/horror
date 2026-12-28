const baseUrlInput = document.getElementById('n8nBaseUrl');
const refreshBtn = document.getElementById('refreshBtn');

async function loadDashboard() {
  const base = baseUrlInput.value.replace(/\/$/, '');
  try {
    const res = await fetch(`${base}/webhook/horror-studio/dashboard`);
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const data = await res.json();
    const m = data.metrics || {};

    document.getElementById('mStories').textContent = m.total_stories_generated ?? 0;
    document.getElementById('mInProd').textContent = m.movies_in_production ?? 0;
    document.getElementById('mCompleted').textContent = m.completed_movies ?? 0;
    document.getElementById('mShorts').textContent = m.shorts_generated ?? 0;
    document.getElementById('mReels').textContent = m.reels_generated ?? 0;
    document.getElementById('mAwaiting').textContent = m.videos_awaiting_approval ?? 0;
    document.getElementById('mPublished').textContent = m.published_videos ?? 0;
    document.getElementById('mErrors').textContent = m.failed_workflow_executions ?? 0;
    document.getElementById('mCost').textContent = `$${Number(m.total_api_cost_usd || 0).toFixed(2)}`;

    renderApprovals(data.pending_approvals || [], base);
    renderProjects(data.recent_projects || []);
    renderPublishHistory(data.publish_history || []);
  } catch (err) {
    document.getElementById('approvalsList').innerHTML = `<p style="color:#ef4444">Unable to reach n8n webhook (${err.message}). Ensure Workflow 05 is active.</p>`;
  }
}

function renderApprovals(items, base) {
  const container = document.getElementById('approvalsList');
  if (!items.length) {
    container.innerHTML = '<p style="color:#9393a8">No videos awaiting approval.</p>';
    return;
  }
  container.innerHTML = items.map(item => `
    <div class="approval-card">
      <div><strong>${item.title}</strong> (${item.project_code})</div>
      <div>Type: <code>${item.asset_type}</code></div>
      <div>${item.preview_url ? `<a href="${item.preview_url}" target="_blank">Preview Video</a>` : 'Stored locally / Drive'}</div>
      <div class="approval-actions">
        <button class="btn approve" onclick="decide('${base}', '${item.approval_token}', 'approve')">Approve & Publish</button>
        <button class="btn reject" onclick="decide('${base}', '${item.approval_token}', 'reject')">Reject</button>
      </div>
    </div>
  `).join('');
}

async function decide(base, token, decision) {
  const notes = decision === 'reject' ? prompt('Enter correction notes:') : 'Approved via Dashboard';
  if (decision === 'reject' && notes === null) return;
  await fetch(`${base}/webhook/horror-studio/approve`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ approval_token: token, decision, notes })
  });
  loadDashboard();
}

function renderProjects(rows) {
  document.getElementById('projectsBody').innerHTML = rows.map(r => `
    <tr>
      <td><code>${r.project_code}</code></td>
      <td>${r.title}</td>
      <td>${r.genre}</td>
      <td>${r.status}</td>
    </tr>
  `).join('');
}

function renderPublishHistory(rows) {
  document.getElementById('publishBody').innerHTML = rows.map(r => `
    <tr>
      <td><code>${r.project_code}</code></td>
      <td>${r.content_type}</td>
      <td>${r.platform}</td>
      <td>${r.platform_url ? `<a href="${r.platform_url}" target="_blank">${r.status}</a>` : r.status}</td>
    </tr>
  `).join('');
}

refreshBtn.addEventListener('click', loadDashboard);
loadDashboard();
