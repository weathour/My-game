#!/usr/bin/env python3
"""Summarize frozen same-input production-runtime measurements; no game mutation."""
from pathlib import Path
import json
root=Path(__file__).resolve().parent
before=json.loads((root/'baseline.json').read_text())
after=json.loads((root/'after.json').read_text())
assert before['fixtures']==after['fixtures']
rows=[]
for old,new in zip(before['reports'],after['reports']):
 assert old['fixture']==new['fixture']
 row={'fixture':old['fixture']}
 for key,report in [('before',old),('after',new)]:
  recovery=report['skill_recovery_exact']
  row[key]={k:report[k] for k in ['outcome','seconds','kills','max_hit','hurt_total','support_damage','boss_support_damage','damage_by_source','paid_mp','natural_mp_recovery','level_hp_recovery']}
  row[key]['skill_hp_recovery']=sum(v['hp'] for v in recovery.values())
  row[key]['skill_mp_recovery']=sum(v['mp'] for v in recovery.values())
  row[key]['skill_shield_grants']=sum(v['shield'] for v in recovery.values())
  row[key]['skill_recovery_by_source']=recovery
 rows.append(row)
result={'fixture_version':1,'human_playtest':False,'same_inputs_verified':True,'samples':rows,'controlled_hits_before':before['controlled'],'controlled_hits_after':after['controlled'],'measurement_limits':['hurt_total/max_hit report post-armor/shield potential damage and may include lethal overkill; actual healing uses ability_effect recipient deltas','level_hp_recovery is the residual HP change on an actual level event after skill heals and hits','natural_mp_recovery sums real per-tick rate limited by pre-tick free mana capacity','no playability or aesthetic acceptance inferred from scripted input','B18 fixed-level combat composition kills quickly without hits under ideal visible-warning input; not a human difficulty claim']}
(root/'comparison.json').write_text(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
for row in rows:
 f=row['fixture'];x=row['before'];y=row['after']
 print(f['stage'],f['team'],f['policy'],x['outcome'],round(x['seconds'],1),'->',y['outcome'],round(y['seconds'],1),'heal',round(x['skill_hp_recovery'],1),'->',round(y['skill_hp_recovery'],1),'support',round(x['support_damage'],1),'->',round(y['support_damage'],1))
