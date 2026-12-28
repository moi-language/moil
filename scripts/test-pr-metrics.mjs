import assert from 'node:assert/strict'

const sha = '1'.repeat(40)
Object.assign(process.env,{RUN_ID:'42',ATTEMPT:'2',REVISION:sha})
const {parse} = await import('./pr-metrics.mjs')
const header = 'schema,version,revision,run_id,attempt,target,level,workload,qualification,status,pairs,checksum,moi_p50_us,moi_p95_us,moi_p99_us,c_p50_us,c_p95_us,c_p99_us,ratio_ppm,lower_ppm,upper_ppm,rss'
const target = 'aarch64-apple-darwin'
const prefix = ['1','dev-'+sha,sha,'42','2',target,'-O2',''].join(',')
const csv = [header,
  prefix+'scalar,exploratory,pass,100,322638,1,2,3,1,2,3,1000000,900000,1050000,unmeasured',
  prefix+'array,exploratory,miss,100,809917188,2,3,4,1,2,3,2000000,1800000,2100000,unmeasured',
  prefix+'audio,exploratory,error,,,,,,,,,,,,unmeasured'].join('\n')
assert.deepEqual(parse(csv,target,'O2').map(c=>c.text),['1.000× pass','2.000× miss','error'])
for (const bad of ['42,2','-O2','dev-'+sha,'pass','audio','322638','1050000'])
  assert.throws(()=>parse(csv.replace(bad,'invalid'),target,'O2'))
console.log('PASS identity, attribution inputs, parity status and malformed report rejection')
