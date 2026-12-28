// Run only from the default branch. Never load code from the measured checkout.
import {execFileSync} from 'node:child_process'
import {createHash} from 'node:crypto'
import {mkdtempSync, writeFileSync, rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import assert from 'node:assert/strict'

const {RUN_ID:id, ATTEMPT:attempt, REVISION:sha} = process.env
const repo = 'moi-language/moil'
function request(path, ...args) {
  return execFileSync('gh',['api','repos/'+repo+'/'+path,...args],{maxBuffer:8388608,timeout:45000})
}
const get = path => JSON.parse(request(path))
const targets = ['aarch64-apple-darwin','aarch64-unknown-linux-gnu','x86_64-unknown-linux-gnu']
const levels = ['O0','O1','O2','O3','Os']
const workloads = ['scalar','array','audio']

export function parse(csv,target,level) {
  const [header,...lines] = csv.trimEnd().split('\n')
  assert.equal(header,'schema,version,revision,run_id,attempt,target,level,workload,qualification,status,pairs,checksum,moi_p50_us,moi_p95_us,moi_p99_us,c_p50_us,c_p95_us,c_p99_us,ratio_ppm,lower_ppm,upper_ppm,rss')
  assert.equal(lines.length,3)
  return lines.map((line,i)=>{
    const cells = line.split(',')
    assert.equal(cells.length,22)
    assert.deepEqual(cells.slice(0,9),['1','dev-'+sha,sha,id,attempt,target,'-'+level,workloads[i],'exploratory'])
    const status = cells[9]
    if (status === 'error') return {status,text:'error'}
    assert(cells[10] === '100' && cells[11] === ['322638','809917188','4211'][i])
    assert(cells.slice(12,21).every(x=>/^\d{1,15}$/.test(x)))
    const [ratio,low,high] = cells.slice(18,21).map(Number)
    assert(low <= high)
    assert.equal(status,high <= 1050000 ? 'pass' : low > 1050000 ? 'miss' : 'inconclusive')
    return {status,text:(ratio/1e6).toFixed(3)+'× '+status}
  })
}

function report() {
  const artifacts = get('actions/runs/'+id+'/artifacts?per_page=100')
  assert(artifacts.total_count <= 100)
  const counts = {pass:0,miss:0,inconclusive:0,error:0}
  const lines = ['| Target | Level | Scalar | Array | Audio |','|---|---|---|---|---|']
  const dir = mkdtempSync(tmpdir()+'/pr-metrics-')
  try {
    for (const target of targets) for (const level of levels) {
      const name = ['native-c-dev',sha,target,level,id,attempt].join('-')
      const artifact = artifacts.artifacts.find(a=>a.name===name && !a.expired)
      if (!artifact) continue
      assert(Number.isSafeInteger(artifact.id) && artifact.size_in_bytes <= 8388608)
      const data = request('actions/artifacts/'+artifact.id+'/zip')
      assert.equal(artifact.digest,'sha256:'+createHash('sha256').update(data).digest('hex'))
      const file = dir+'/report.zip'
      writeFileSync(file,data)
      const csv = execFileSync('unzip',['-p',file,'analytics.csv'],{encoding:'utf8',maxBuffer:65536,timeout:5000,env:{PATH:process.env.PATH}})
      const cells = parse(csv,target,level)
      for (const cell of cells) counts[cell.status]++
      lines.push('| '+target+' | -'+level+' | '+cells.map(c=>c.text).join(' | ')+' |')
    }
  } finally { rmSync(dir,{recursive:true,force:true}) }
  const total = Object.values(counts).reduce((a,b)=>a+b,0)
  return ['[Benchmark run](https://github.com/'+repo+'/actions/runs/'+id+'/attempts/'+attempt+') · '+total+'/45 observations · '+counts.pass+' pass · '+counts.miss+' miss · '+counts.inconclusive+' inconclusive · '+counts.error+' error',
    '', 'Moi/C latency ratio. Lower is faster. Pass requires the upper confidence bound to be at most 1.05. Exploratory measurements.', '', ...lines].join('\n')
}

async function main() {
  assert(/^[1-9]\d*$/.test(id) && /^[1-9]\d*$/.test(attempt) && /^[a-f0-9]{40}$/.test(sha))
  const run = get('actions/runs/'+id+'/attempts/'+attempt)
  assert(run.head_sha===sha && run.status==='completed' && run.event==='push' && run.head_repository.full_name===repo && run.path==='.github/workflows/native-c.yml')
  const matches = get('commits/'+sha+'/pulls').filter(pr=>pr.head.sha===sha && pr.head.repo?.full_name===repo && pr.head.ref===run.head_branch)
  if (!matches.length) return
  const summary = report()
  for (const match of matches) {
    const pr = get('pulls/'+match.number)
    if (pr.head.sha !== sha) continue
    const marker = '<!-- moil-metrics-'+id+'-'+attempt+' -->'
    const body = [marker,'### Moi metrics · PR #'+pr.number,'','Opened by @'+pr.user.login+' · '+sha.slice(0,12)+' · '+pr.changed_files+' changed files · +'+pr.additions+' / −'+pr.deletions,'',summary].join('\n')
    const path = 'issues/'+pr.number+'/comments'
    if (get(path+'?per_page=100').some(c=>c.user.login==='github-actions[bot]' && c.body.startsWith(marker))) continue
    request(path,'--method','POST','-f','body='+body)
  }
}
if (process.argv[1]?.endsWith('/pr-metrics.mjs')) await main()
