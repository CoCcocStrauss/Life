import SwiftUI

extension Store{
    var hasHint:Bool{studio.hints && studio.alerts.contains{!$0.seen && sameDay($0.date,now) && item($0.record) != nil}}
    func recordTransition(_ old:Item,_ m:Item){
        if old.visitState == .date,m.visitState == .date,abs(old.date.timeIntervalSince(m.date))>55 {
            var st=studio
            if !sameDay(old.date, m.date) { st.checked.removeValue(forKey:"meet"+m.id.uuidString) }
            let first=st.alerts.first{$0.record==m.id && $0.type=="move" && !$0.seen}?.before ?? old.date
            st.alerts.removeAll{$0.record==m.id && $0.type=="move" && !$0.seen}
            if abs(m.date.timeIntervalSince(first))>55 {
                st.alerts.insert(UpdateEvent(record:m.id,date:now,before:first,after:m.date,type:"move"),at:0)
            }
            studio=st
        }else if old.visitState == .date && m.visitState != .date{
            var st=studio
            st.checked.removeValue(forKey:"meet"+m.id.uuidString)
            st.alerts.removeAll{$0.record==m.id && !$0.seen}
            studio=st
        }
    }
    func refreshUpdates(){
        var st=studio,changed=false
        let before=st.alerts.count,renew=st.renewHints,birthday=st.upcomingBirthdays
        st.alerts.removeAll{e in
            guard let m=item(e.record) else{return true}
            if !e.seen && e.type=="renew"{return m.done || m.due != e.after || !renew}
            if !e.seen && e.type=="birthday"{return !birthday}
            return e.date<shiftDay(now,-60)
        }
        if before != st.alerts.count{changed=true}
        for m in book.entries where active(m.track){
            let key:String,day:Date
            if st.renewHints,m.file?.desk=="subscription",!m.done,let due=m.due {day=due;key="renew"}
            else if st.upcomingBirthdays,m.kind == .birthday{day=m.birthday(now);key="birthday"}
            else{continue}
            guard dayStart(day)>=dayStart(now),dayStart(day)<=shiftDay(dayStart(now),key=="birthday" ? 7:1),
                  !st.alerts.contains(where:{$0.record==m.id && $0.type==key && $0.after.map{sameDay($0,day)}==true}) else{continue}
            st.alerts.insert(UpdateEvent(record:m.id,date:now,after:day,type:key),at:0);changed=true
        }
        if changed{st.alerts=Array(st.alerts.prefix(120));studio=st}
    }
    func markSeen(_ id:UUID?=nil){
        var st=studio
        for i in st.alerts.indices where id==nil || st.alerts[i].record==id{st.alerts[i].seen=true}
        studio=st
    }
    func noteOnce(_ key:String,_ date:Date){
        var st=studio
        st.checked=st.checked.filter{$0.value>shiftDay(date,-45)}
        st.checked[key]=date;studio=st;book.lastHello=date
    }
    var thisWeek:[Item]{
        var cal=Calendar.current;cal.firstWeekday=2
        let start=cal.dateInterval(of:.weekOfYear,for:now)?.start ?? dayStart(now)
        return book.entries.filter{$0.file?.desk=="activity" && $0.date>=start && $0.date<=now.addingTimeInterval(60)}
    }
    func plannedGreeting(_ t:Date)->Bool{
        guard arriving==nil,waitingFor==nil else{return false}
        let st=studio
        if st.meetNudges {
            let visits=book.entries.filter{$0.visitState == .date && $0.date>=t && $0.date.timeIntervalSince(t)<3600 && active($0.track)}.sorted{$0.date<$1.date}
            for m in visits {
                let k="meet"+m.id.uuidString
                guard st.checked[k]==nil,!m.person.isEmpty,!m.person.folded.hasAny(book.avoid ?? []) else{continue}
                let past=withPerson(m.person).first{$0.id != m.id && !$0.pendingTopic.isEmpty && $0.visitState != .date}
                guard let topic=m.pendingTopic.isEmpty ? past:m as Item? else {continue}
                markSeen(m.id);noteOnce(k,t)
                let line=topic.pendingTopic.brief(100)
                respond("一会儿见\(m.person)，你上次说想聊这件事。\n\(line)","You’re seeing \(m.person) soon. Here’s what you wanted to bring up.\n\(line)",Dialogue(topic:"meetPrompt",source:topic.id,anchor:m.id),buttons:["talked","laterMeet","seeMeet"],reference:m.id)
                return true
            }
        }
        if let last=book.lastHello,t.timeIntervalSince(last)<1800{return false}
        for w in activeTools where w.follows {
            guard let m=rowsFor(w.id).first(where:{row in w.stamp(row).map{sameDay($0,t)}==true && st.checked["tool"+row.id.uuidString]==nil}) else{continue}
            noteOnce("tool"+m.id.uuidString,t)
            respond("今天的「\(w.name)」里有一条「\(m.text.brief())」。要补两句吗？","You have “\(m.text.brief())” in \(w.name) today. Add a note?",Dialogue(topic:"project",source:m.id),buttons:["read","leave"],reference:m.id)
            return true
        }
        if checkMoney(at:t){return true}
        let p=st.plan
        guard st.checked["quiet"].map({sameDay($0,t)}) != true,!p.resting(t),active(p.track),t>=p.started else{return false}
        let cal=Calendar.current
        let mins=cal.component(.hour,from:t)*60+cal.component(.minute,from:t)
        let exercise=thisWeek
        for i in [1,2,0] where p.enabled[i] && p.level[i]>0 && mins>=p.times[i] && mins-p.times[i]<=120{
            if i==0 && cal.component(.weekday,from:t) != 1{continue}
            if i==1 && (exercise.count>=p.weekly || exercise.contains(where:{sameDay($0.date,t)})){continue}
            let key="plan\(i)"
            let follow=st.checked[key].map{sameDay($0,t)}==true
            if follow && (p.level[i] != 2 || t.timeIntervalSince(st.checked[key]!)<1800 || st.checked[key+"b"].map{sameDay($0,t)}==true){continue}
            let prior=(0..<3).contains{j in j != i && st.checked["plan\(j)"].map{sameDay($0,t)}==true}
            if prior{continue}
            noteOnce(key+(follow ? "b":""),t)
            let count=exercise.count
            let cn=["今天想一起翻翻这周的记录吗？","这周记了 \(count) 次运动。今天想动一动，还是休息？","差不多到你想收工的时间了。手头的事能留到明天吗？"]
            let eng=["Look back on this week together?","You logged \(count) workouts this week. Move a little or rest today?","It’s close to your wind-down time. Can this wait until tomorrow?"]
            let goal=p.goals[i].clean
            let prefix=goal.isEmpty ? "":goal+"\n"
            respond(prefix+(follow ? "我来问最后一次。今天还继续吗？":cn[i]),prefix+(follow ? "Last check-in. Still up for it?":eng[i]),Dialogue(topic:"health\(i)"),buttons:[i==1 ? "exercise":"review","restToday","pauseSeven"])
            if let id=lastLine?.id{update(id){$0.restricted=true}}
            return true
        }
        return false
    }
    func suggestGrouping(_ pool:[Item],_ t:Date)->Bool{
        var skip=Set(studio.dismissClips)
        skip.formUnion(book.entries.filter{$0.workspace != nil}.compactMap(\.link))
        let clips=pool.filter{$0.kind == .clips && !$0.confidential && !$0.hidden && !skip.contains($0.id) && $0.date>=shiftDay(t,-30) && $0.date<=t}
        guard clips.count>=3 else{return false}
        var groups=[String:[UUID]]()
        for m in clips{
            guard let file=m.file else{continue}
            for name in [file.tag.clean,file.place.clean] where !name.isEmpty{
                let key=name.folded
                if groups[key]?.last==m.id{continue}
                groups[key,default:[]].append(m.id)
                if let ids=groups[key],ids.count==3{
                    studio.dismissClips.append(contentsOf:ids)
                    book.lastHello=t
                    respond("最近存了三条跟「\(name.brief(25))」有关的。要不要放到一张表里，留着慢慢挑？","Three recent saves mention “\(name.brief(25))”. Put them side by side?",Dialogue(topic:"bundle",matches:ids),buttons:["buildTogether","leave"])
                    return true
                }
            }
        }
        return false
    }
    func handleFollowup(_ q:String,_ action:String?,_ d:Dialogue)->Bool{
        if d.topic=="bundle",let ids=d.matches {
            if action=="buildTogether" || ["一起整理","好","好啊","行","yes","organize"].contains(q){
                let valid=ids.filter{item($0)?.kind == .clips && item($0)?.confidential==false}
                if valid.isEmpty{respond("这几条已经收起来了。","Those saves are no longer available.",Dialogue());return true}
                respond("原来的收藏我会留着。","Your original saves stay put.",Dialogue())
                push(.screen(.builder(nil,valid)));return true
            }
            if action=="leave" || ["不了","先放着","no"].contains(q){respond("好。","Okay.",Dialogue());return true}
        }
        if d.topic=="meetPrompt",let id=d.source {
            if action=="seeMeet",let v=item(d.anchor){editRecord(v);return true}
            if action=="talked" || ["聊过了","问过了","asked"].contains(q){
                markDiscussed(id);respond("好，记下了。","Got it.",Dialogue());return true
            }
            if action=="laterMeet" || ["下次再说","下回再说","next time"].contains(q){
                respond("好，下次见面再说。","I’ll keep it for next time.",Dialogue());return true
            }
        }
        if d.topic.hasPrefix("health"){
            if action=="exercise"{push(.entry("activity",nil,nil));return true}
            if action=="review"{push(.screen(.health));return true}
            if action=="pauseSeven" || ["暂停一周","pause a week"].contains(q){
                studio.plan.restUntil=shiftDay(dayStart(now),7);respond("好，接下来一周不催。","No nudges for a week.",Dialogue());return true
            }
            if action=="restToday" || ["今天休息","今天歇歇","rest today"].contains(q){
                noteOnce("quiet",now);respond("好，今天不再问啦。","Rest today. I’ll leave you to it.",Dialogue());return true
            }
        }
        return false
    }
}
struct HealthSettings:View{
    @EnvironmentObject var s:Store
    @State private var selected=1
    var body:some View{
        let p=s.studio.plan
        let names=HealthPlan.labels(s.en)
        ScrollView{
            VStack(alignment:.leading,spacing:3){
                HStack{
                    ToolModes(titles:names,choice:$selected)
                    IconKey(p.enabled[selected] ? "checkmark.circle.fill":"circle",s.tr("启用","Enable"),18){
                        s.studio.plan.enabled[selected].toggle()
                    }.padding(.trailing,-10)
                }.padding(.bottom,13)
                if p.enabled[selected]{
                    if selected==1{
                        HStack(alignment:.firstTextBaseline,spacing:9){
                            Text("\(s.thisWeek.count)").font(.system(size:32,weight:.medium))
                            Text("/ \(p.weekly)").font(.system(size:18)).foregroundStyle(Color.sub)
                            Text(s.tr("本周运动","This week")).font(.system(size:12.5))
                            Spacer()
                            IconKey("plus",s.tr("记运动","Log exercise"),18){s.push(.entry("activity",nil,nil))}.padding(.trailing,-10)
                        }.padding(.bottom,16)
                    }
                    PaperField(s.tr("目标","Goal"),$s.studio.plan.goals[selected],3)
                    if selected==1{
                        PaperRow(s.tr("每周","Weekly")){
                            HStack(spacing:0){
                                Text(String(p.weekly)+s.tr(" 次"," times")).monospacedDigit()
                                Spacer()
                                IconKey("minus",s.tr("减少","Less"),14){s.studio.plan.weekly-=1}.disabled(p.weekly<=1)
                                IconKey("plus",s.tr("增加","More"),14){s.studio.plan.weekly+=1}.disabled(p.weekly>=21)
                            }.padding(.trailing,-10)
                        }
                    }
                    PaperRow("Master"){
                        ToolModes(titles:s.en ? ["Quiet","Nudge","Follow up"]:["只记录","提醒我","盯紧点"],choice:$s.studio.plan.level[selected])
                    }
                    if p.level[selected]>0{
                        PaperRow(selected==0 ? s.tr("周日回顾","Sunday"):s.tr("提醒时间","Check in")){
                            DatePicker("",selection:Binding(get:{dayStart(s.now).addingTimeInterval(Double(p.times[selected])*60)},set:{s.studio.plan.times[selected]=Calendar.current.component(.hour,from:$0)*60+Calendar.current.component(.minute,from:$0)}),displayedComponents:.hourAndMinute).datePickerStyle(.compact).labelsHidden()
                        }
                    }
                }
                Text(s.tr("健康计划","Plan")).font(.system(size:15,weight:.semibold)).padding(.top,28).padding(.bottom,10)
                PaperRow(s.tr("跟随主线","Track")){
                    Menu{
                        Button(s.tr("长期","Ongoing")){s.studio.plan.track=nil}
                        ForEach(s.tracks){t in Button(t.title(s.en)){s.studio.plan.track=t.id}}
                    }label:{Text(s.track(p.track)?.title(s.en) ?? s.tr("长期","Ongoing"))}.menuStyle(.borderlessButton).fixedSize()
                }
                PaperRow(s.tr("结束日","End date")){
                    if let end=p.end {
                        PaperDate(date:Binding(get:{end},set:{s.studio.plan.end=$0}),timed:false)
                        Spacer()
                        IconKey("xmark",s.tr("清除","Clear"),13){s.studio.plan.end=nil}.padding(.trailing,-10)
                    }else{
                        Button(s.tr("不限","No end date")){s.studio.plan.end=shiftDay(s.now,28)}
                    }
                }
                Button{
                    var updated=p
                    if updated.resting(s.now){updated.restUntil=nil;if let d=p.end,d<dayStart(s.now){updated.end=nil};updated.started=s.now}
                    else{updated.restUntil=shiftDay(dayStart(s.now),7)}
                    s.studio.plan=updated
                }label:{
                    HStack(spacing:12){Glyph(p.resting(s.now) ? "play":"pause",15);Text(p.resting(s.now) ? s.tr("从今天继续","Resume today"):s.tr("暂停一周","Pause a week"))}
                        .font(.system(size:13.5)).frame(minHeight:48)
                }
                VStack(spacing:0){
                    Line5(icon:"moon",text:s.tr("睡眠","Sleep")){s.push(.desk("sleep"))}
                    Line5(icon:"figure.walk",text:s.tr("运动记录","Exercise log")){s.push(.desk("activity"))}
                    ForEach(s.thisWeek){m in CabinetRow(m:m)}
                }.padding(.top,21)
            }.padding(.vertical,6)
        }
    }
}

struct UpdatesView:View{
    @EnvironmentObject var s:Store
    func date(_ d:Date)->String{
        shortDate(d,s.en)+" "+d.formatted(date:.omitted,time:.shortened)
    }
    func caption(_ e:UpdateEvent)->String{
        if e.type=="move",let a=e.before,let b=e.after{return date(a)+" → "+date(b)}
        guard let d=e.after else{return ""}
        return s.dayLabel(d,s.en)+"  "+(e.type=="birthday" ? s.tr("生日","Birthday"):s.tr("到期","Renewal"))
    }
    var body:some View{
        VStack{
            HStack{
                Button(s.tr("全部收起","Clear hints")){s.markSeen()}.font(.system(size:13))
                Spacer()
                IconKey("slider.horizontal.3",s.tr("偏好","Preferences")){s.push(.screen(.preferences))}
            }
            ScrollView{
                LazyVStack(spacing:0){
                    if s.studio.alerts.isEmpty{EmptyMark()}
                    ForEach(s.studio.alerts){e in
                        if let m=s.item(e.record){
                            Button{s.markSeen(m.id);s.editRecord(m)}label:{
                                HStack(spacing:12){
                                    Glyph(e.type=="move" ? "person.2":e.type=="birthday" ? "birthday.cake":"repeat",17)
                                    VStack(alignment:.leading,spacing:6){
                                        Text(e.type=="move" ? s.tr("约见已改期","Meetup moved"):e.type=="renew" ? s.tr("订阅","Subscription"):s.tr("生日","Birthday")).fontWeight(e.seen ? .regular:.semibold)
                                        Text(caption(e)).font(.system(size:12)).foregroundStyle(Color.sub)
                                    }
                                    Spacer();Glyph("chevron.right",11)
                                }.frame(minHeight:74)
                            }
                        }
                    }
                }
            }
        }
    }
}
struct InteractionPrefs:View{
    @EnvironmentObject var s:Store
    @State var tab=1
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:15){
                Toggle(s.tr("提示最近变化","Highlight changes"),isOn:$s.studio.hints)
                Toggle(s.tr("续费前一天","Before renewals"),isOn:$s.studio.renewHints)
                Toggle(s.tr("生日前一周","Before birthdays"),isOn:$s.studio.upcomingBirthdays)
                Toggle(s.tr("约见前聊一句","Before meetups"),isOn:$s.studio.meetNudges)
                Toggle(s.tr("Atlas 总览含私人记录","Private items in Atlas overview"),isOn:$s.studio.privateAtlas)
                Divider()
                Text(s.tr("长按底栏","Tab shortcuts")).fontWeight(.semibold)
                Picker("",selection:$tab){
                    ForEach(0..<5,id:\.self){i in Text(s.tabNames[i]).tag(i)}
                }.pickerStyle(.segmented).labelsHidden()
                ForEach(0..<3,id:\.self){i in
                    HStack{
                        Glyph(["arrow.up.left","arrow.up","arrow.up.right"][i],15)
                        Menu{
                            ForEach(DockAction.allCases.filter{$0 != .search}){a in
                                Button(a.name(s.en)){s.setSlot(tab,i,a)}
                            }
                            if !s.activeTools.isEmpty{
                                Divider()
                                ForEach(s.activeTools){w in Button(w.name){s.setToolSlot(tab,i,w.id)}}
                            }
                        }label:{Text(s.slotTool(tab,i)?.name ?? s.dockChoices(tab)[i].name(s.en));Spacer();Glyph("chevron.down",10)}.menuStyle(.borderlessButton)
                    }.frame(height:32)
                }
                Button(s.tr("恢复默认","Reset shortcuts")){s.studio.fan[String(tab)]=nil;for i in 0..<3{s.setToolSlot(tab,i,nil)}}
            }.toggleStyle(.switch).padding(.vertical,10)
        }
    }
}

