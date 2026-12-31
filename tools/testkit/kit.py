import sys
src,kit,out=sys.argv[1:]
t=open(src,encoding="utf8").read(); k=open(kit).read()
i=t.index('class="ReplicatedStorage"'); j=t.index('</Properties>',i)+len('</Properties>')
item='<Item class="ModuleScript" referent="TESTKIT0"><Properties><string name="Name">TestKit</string><ProtectedString name="Source"><![CDATA['+k+']]></ProtectedString></Properties></Item>'
b=t[:j]+item+t[j:]
a="turretService:SetWeakSpotService(weakSpotService)"
assert b.count(a)==1
h=a+"""
do for n,o in {GunTest=turretService,CombatTest=combatService,WeakTest=weakSpotService,FactoryTest=factoryService,EconomyTest=economyService,TransportTest=transportService,CityTest=cityCoreService,RuinTest=destructionService} do local g=Instance.new("BindableFunction") g.Name=n g.Parent=game:GetService("ServerStorage") g.OnInvoke=function(m,...) return (o::any)[m](o,...) end end end
do local g=Instance.new("BindableFunction") g.Name="GunTier" g.Parent=game:GetService("ServerStorage") g.OnInvoke=function(at,tier) local t:any=turretService local best,gap=nil,1e9 for _,r in t._records do local d=(r.muzzle.Position-at).Magnitude if d<gap then best,gap=r,d end end t:_raiseTo(best,tier) return best.profile.Name.." "..math.floor(gap) end end
do local g=Instance.new("BindableFunction") g.Name="AiTest" g.Parent=game:GetService("ServerStorage") g.OnInvoke=function(m) local a:any=aiKaijuService local d=a and a._mind if not d then return "none" end
 return string.format("%s stop%d focus=%s city=%s lvl=%d hp=%d", tostring(d._cityStage), d._rampageIndex or 0, tostring(d._focusId), tostring(d._targetCityId), economyService._evolutionLevel, math.floor(a._lastHealth or 0)) end end
do local g=Instance.new("BindableFunction") g.Name="Drive" g.Parent=game:GetService("ServerStorage") g.OnInvoke=function(p,unitId,tier) local f:any=factoryService local city=p:GetAttribute("AssignedCityId")
 for _,r in f._factories do if r.cityId==city then f:_setFactoryState(r,"Captured") r.ownerTeam="Human" f:_setTier(r,tier or 3)
  local unit=require(game.ReplicatedStorage.Shared.UnitContract).Get(unitId) local v=f:_spawnVehicle(r,unit,p) if not v then return "no spawn" end
  p.Character:PivotTo(v.rootPart.CFrame*CFrame.new(8,4,0)) task.wait(.6) f:_assignDriver(v,p,true) return v.model.Name.." "..tostring(v.rootPart.Position) end end return "no factory" end end
do local g=Instance.new("BindableFunction") g.Name="Squad" g.Parent=game:GetService("ServerStorage") g.OnInvoke=function(unitId,count,at,tier) local f:any=factoryService local made={}
 for _,r in f._factories do f:_setFactoryState(r,"Captured") r.ownerTeam="Human" f:_setTier(r,tier or 3)
  local unit=require(game.ReplicatedStorage.Shared.UnitContract).Get(unitId)
  while #made<count do local v=f:_spawnVehicle(r,unit,nil) if not v then break end
   local a=#made/count*math.pi*2 v.model:PivotTo(CFrame.new(at+Vector3.new(math.cos(a)*40,0,math.sin(a)*40))) made[#made+1]=v.model.Name end
  if #made>=count then break end end return table.concat(made,",") end end
"""
b=b.replace(a,h)
e="economyService:SetAiEvolutionCallback(function(evolutionId)"
assert b.count(e)==1
b=b.replace(e,"""do local g=Instance.new("BindableFunction") g.Name="EvolveTest" g.Parent=game:GetService("ServerStorage") g.OnInvoke=function(id) economyService:_grow(id) evolve(id) economyService:_syncKaijuEnergy(nil) return table.concat(economyService:GetEvolutions(),",") end end
"""+e)
b=b.replace("combatService:SetNoiseCallback(noise)","combatService:SetNoiseCallback(noise)\ntask.defer(function() local g=Instance.new('BindableFunction') g.Name='PowerTest' g.Parent=game:GetService('ServerStorage') g.OnInvoke=function(m,...) return (powerService::any)[m](powerService,...) end end)")
z="combatService:SetAirstrikeService(airstrikeService)"
assert b.count(z)==1
b=b.replace(z,z+"\ndo local g=Instance.new('BindableFunction') g.Name='StrikeTest' g.Parent=game:GetService('ServerStorage') g.OnInvoke=function(m,...) return (airstrikeService::any)[m](airstrikeService,...) end end")
b=b.replace("combatService:SetNoiseCallback(noise)","combatService:SetNoiseCallback(noise)\ntask.defer(function() local g=Instance.new('BindableFunction') g.Name='FightTest' g.Parent=game:GetService('ServerStorage') g.OnInvoke=function(m,...) return (combatService::any)[m](combatService,...) end end)")
r="rampageService:Start("
if b.count(r)>=1:
    pass
b=b.replace("combatService:SetNoiseCallback(noise)","combatService:SetNoiseCallback(noise)\ntask.defer(function() local g=Instance.new('BindableFunction') g.Name='RampageTest' g.Parent=game:GetService('ServerStorage') g.OnInvoke=function(m,...) return (rampageService::any)[m](rampageService,...) end g=Instance.new('BindableFunction') g.Name='BroodTest' g.Parent=game:GetService('ServerStorage') g.OnInvoke=function(at,kind,mobId,raids) local b:any=broodService local C:any=require(game.ReplicatedStorage.Shared.BroodContract) local rec:any=b:_hatch(nil,at,kind,C.GetMob(mobId),os.clock()) rec.raids=raids task.spawn(function() while rec.model.Parent do rec.model:SetAttribute('TKprey',if rec.prey then rec.prey.kind..' '..rec.prey.model.Name else 'none') rec.model:SetAttribute('TKroute',rec.routeGoal~=nil) task.wait(.1) end end) return b:GetAliveCount() end end)")
assert b.count("nestService:Start()")==1
b=b.replace("nestService:Start()","""nestService:Start()
task.defer(function() local g=Instance.new('BindableFunction') g.Name='AirTest' g.Parent=game:GetService('ServerStorage') g.OnInvoke=function(m,a,b2,c)
 local air:any,jets:any,nests:any=airbaseService,jetService,nestService
 if m=='open' then local n=0 for _,base in air._bases do air:_openBase(base) n+=1 end return n
 elseif m=='buy' then local p=a for _,base in air._bases do if base.city.cityId==p:GetAttribute('AssignedCityId') then air:_openBase(base) economyService:AwardPoints(p,b2 or 500) jets:_syncGates() p.Character:PivotTo(base.base.stand*CFrame.new(0,5,-5.5)) task.wait(.5) jets._gates[base.city.cityId].restsUntil=0 return tostring(jets:TryBuy(p,base.city.cityId))..' at '..tostring(base.base.gate//1) end end return 'no base'
 elseif m=='gate' then for _,base in air._bases do if base.city.cityId==a:GetAttribute('AssignedCityId') then return base.base.gate,base.base.frame,base.isOpen,base.progress end end
 elseif m=='jets' then local o={} for id,j in jets._jets do local at=j.model:GetPivot() o[#o+1]=string.format('%s %s pilot=%s hp=%d v=%d at=%s hurt=%d seat=%s',id,j.phase,tostring(j.pilot),j.health,j.velocity.Magnitude,tostring(at.Position//1),os.clock()-j.hurtAt<99 and 1 or 0,tostring(j.seat.Occupant~=nil)) end return 'JETS '..table.concat(o,' | ')
 elseif m=='own' then local o={} for id,up in air._byId do local cr=up.flyer.craft o[#o+1]=id..' '..cr.phase..' '..tostring(cr.position//1)..(up.flyer.rival and ' RIVAL' or '') end return 'OWN '..table.concat(o,' | ')
 elseif m=='wake' then local n=nests._nests[a or 1] nests:_wake(n) return tostring(n.plan.center//1)..' '..n.plan.id
 elseif m=='nests' then local o={} for _,n in nests._nests do o[#o+1]=n.plan.id..' '..n.state..' eggs'..n.eggs..' p'..n.progress..' '..tostring(n.plan.center//1) end for id,f in nests._flyers do o[#o+1]=id..' '..f.flight.phase..' '..tostring(f.flight.craft.position//1)..' prey='..(f.prey and f.prey.kind or 'none') end return 'NESTS '..table.concat(o,' | ')
 elseif m=='call' then local o:any=({air=air,jets=jets,nests=nests})[a] return o[b2](o,table.unpack(c or {})) end return 'what?' end end)""")
# A pilot for test flights: workspace attribute AutoFly = "kaiju" goes at it pass after pass, "ram" goes into it, and a Vector3 goes there.
_r="function JetController:_read(dt: number): JetFlight.Input"
assert b.count(_r)==1
b=b.replace(_r,"""function JetController:_auto(): any
 local want:any, state:any = Workspace:GetAttribute("AutoFly"), self._state
 if want==nil or not state then return nil end
 local at:any = want
 if typeof(want)=="string" then local k:any=game:GetService("CollectionService"):GetTagged("AiKaiju")[1] or Workspace:FindFirstChild("TestPrey") if not k then return nil end at=k:GetPivot().Position+Vector3.new(0,if want=="ram" then 10 else 20,0) end
 local offset=at-state.frame.Position local distance=offset.Magnitude local s:any=self
 if want=="kaiju" then if not s._autoAway and distance<170 then s._autoAway=true elseif s._autoAway and distance>470 then s._autoAway=false end else s._autoAway=false end
 local goal if s._autoAway then local flat=state.frame.LookVector*Vector3.new(1,0,1) flat=if flat.Magnitude>0.05 then flat.Unit else Vector3.new(0,0,1) goal=flat+Vector3.new(0,math.clamp((at.Y+170-state.frame.Position.Y)/160,-0.4,0.6),0) else goal=offset.Unit end
 local it=state.frame:VectorToObjectSpace(goal.Unit) local off=math.acos(math.clamp(-it.Z,-1,1)) local over=math.atan2(it.X,it.Y)
 local input={pitch=0,roll=0,yaw=0,throttle=0} local side,up=math.atan2(it.X,-it.Z),math.atan2(it.Y,-it.Z) local bank=JetFlight.Bank(state.frame)
 if off>math.rad(25) then input.roll=math.clamp(over*1.2-state.rolling*0.22,-1,1) input.pitch=if math.abs(over)<0.9 then math.clamp(off*2.4,0,1) else 0
 else local flat=side*math.cos(bank)+up*math.sin(bank) local lean=math.clamp(flat*6,-1.2,1.2) input.roll=math.clamp((lean-bank)*1.3-state.rolling*0.2,-1,1) input.pitch=math.clamp(up*5,-1,1) input.yaw=math.clamp(side*6,-1,1) end
 if s._autoAway then input.throttle=1 elseif distance<330 then input.throttle=-0.6 end
 return input end

"""+_r+"""
	do local auto=(self::any):_auto() if auto then self:_pushMouse(dt) return auto end end""")
import re
count={}
import bisect
_n=[(m.end(),m.group(1)) for m in re.finditer(r'<string name="Name">(\w+)</string>',b)]
_e=[x[0] for x in _n]
def rep(m):
    i=bisect.bisect_right(_e,m.start())-1
    n=_n[i][1] if i>=0 else "?"
    count[n]=count.get(n,0)+1
    return 'task.spawn(function(h,d,w) if h.MaxHealth>400 then local g=game:GetService("ServerStorage") g:SetAttribute(w,(g:GetAttribute(w) or 0)+d) end h:TakeDamage(d) end, %s, %s, "hurt_%s_%d")'%(m.group(1),m.group(2),n,count[n])
b=re.sub(r'([\w.]+):TakeDamage\((.*)\)',rep,b)
print(count)
open(out,"w",encoding="utf8").write(b)
