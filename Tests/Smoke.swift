import SwiftUI
@main struct Verify {
    @MainActor static func main() throws {
        let url=FileManager.default.temporaryDirectory.appendingPathComponent("LifeSmoke-\(UUID().uuidString)")
        let s=Store(testFolder:url)
        precondition(s.error == nil)
        let open=s.book.views[0]
        let gifts=s.book.views[1]
        func selected(_ q:Extraction)->[Item] { q.rows(s.book.entries,en:s.en) }
        precondition(selected(open).count == 2)
        s.editKind = .task
        s.composer = "Take a walk"
        s.send()
        precondition(selected(open).count == 3)
        let id=s.current!.id
        s.toggle(id)
        precondition(selected(open).count == 2)
        precondition(selected(gifts).count == 3)
        let total=selected(gifts).compactMap(\.cents).reduce(0,+)
        precondition(total==61300)
        var totals=Extraction(.gift)
        totals.grouped=true
        let stats=totals.summaries(s.book.entries,en:false)
        precondition(stats.first?.id == "Lin" && stats.count == 3 && stats[0].count == 3)
        precondition(totals.csv(s.book.entries,en:false).contains("613.00"))
        var f=gifts
        f.minimum="100"
        f.projection=[.name,.price]
        f.sort = .price;f.ascending=true
        precondition(selected(f).map{$0.cents} == [16800,38000])
        let csv=f.csv(s.book.entries,en:false)
        precondition(csv.contains("168.00") && !csv.contains("65.00") && !csv.contains("Lin"))
        print("Filtered CSV:",csv)
        f.period=30
        precondition(selected(f).count == 1)
        f.period = -1
        f.since=Calendar.current.date(byAdding:.day,value:-6,to:Date())!
        precondition(selected(f).count == 1)
        let gift = Item(kind:.gift,text:"=SUM(1,2)",byMail:true,person:"Lin",cents:1000)
        s.add(gift)
        precondition(selected(Extraction(.mail)).count==1)
        precondition(gifts.csv(s.book.entries,en:true).contains("'=SUM(1,2)"))
        let posts = selected(Extraction(.memory))
        s.derive(posts.first!);s.derive(posts.first!)
        precondition(selected(open).count == 3)
        s.start(minutes:5);s.pause()
        precondition(s.book.session?.left != nil)
        s.pause()
        s.book.session!.end=Date.distantPast
        s.tick();s.tick()
        precondition(selected(Extraction(.focus)).count==1 && s.book.checkIn)
        s.book.views.append(f)
        let reload=Store(testFolder:url)
        precondition(reload.error==nil)
        precondition(reload.book.entries.count == s.book.entries.count && reload.book.views.last == f)
        print("OK: file roundtrip, custom dates, columns, sums, repeated conversions, timer, task, mail")
        let state=Store(demo:true)
        let midday=Calendar.current.date(bySettingHour:12,minute:0,second:0,of:Date())!
        state.now=midday
        let tomorrow=shiftDay(midday,1)
        precondition(state.today.count==3 && state.open.count==2)
        precondition(state.groups(state.today).count==3 && state.groups(state.today,categories:true).count==3)
        let idTrack=state.tracks.first!.id
        let future=Item(kind:.task,text:"tomorrow",track:idTrack,category:"写作",planned:tomorrow)
        state.add(future)
        precondition(state.today.count==3 && state.planned(tomorrow).count==1)
        var plan=Extraction(.task)
        plan.dateField = .planned;plan.lane=idTrack;plan.category="写作";plan.since=tomorrow;plan.until=tomorrow;plan.period = -1
        precondition(plan.rows(state.book.entries,en:false).map(\.id)==[future.id])
        state.shelve()
        precondition(state.open.isEmpty && state.planned(tomorrow).count==1)
        state.undoShelve()
        precondition(state.open.count==2)
        var t=state.track(idTrack)!
        t.pace = .rest
        state.start(minutes:10)
        state.saveTrack(t,voice:Voice())
        precondition(state.book.session == nil && state.item(future.id)?.day == nil && state.open.count==1)
        precondition(state.stream(0).allSatisfy{$0.track != t.id} && state.stream(2).contains{$0.track==t.id})
        t.pace = .explore
        state.saveTrack(t,voice:Voice(alias:"Career"))
        precondition(state.open.count==1 && state.planned(tomorrow).isEmpty && state.author(idTrack.uuidString)=="Career")
        state.update(future.id){$0.unscheduled=false;$0.planned=midday}
        state.toggle(future.id)
        state.add(Item(kind:.application,text:"role",track:idTrack,stage:3))
        t.pace = .closed
        state.saveTrack(t,voice:Voice());state.saveTrack(t,voice:Voice())
        let farewells=state.book.entries.filter{$0.special=="farewell"}
        precondition(farewells.count==1 && farewells[0].text.contains("1 份 Offer"))
        precondition(state.stream(0).contains{$0.id==farewells[0].id})
        state.now=tomorrow
        state.refreshDigest();state.refreshDigest()
        precondition(state.today.isEmpty)
        precondition(state.book.entries.filter{$0.special=="digest" && sameDay($0.date,tomorrow)}.count==1)
        let last=state.tasks.first{$0.english=="Pick a gift for Lin"}!
        state.toggle(last.id)
        precondition(sameDay(state.item(last.id)!.finished!,tomorrow))
        precondition(state.rules.allSatisfy{!$0.enabled})
        var r=state.rules[0];r.minute=0;r.enabled=true;state.saveRule(r)
        precondition(state.dueRule?.id==r.id)
        state.answer(r,2)
        precondition(state.dueRule==nil)
        state.now=tomorrow.addingTimeInterval(601)
        precondition(state.dueRule?.id==r.id)
        state.answer(r,1)
        precondition(state.dueRule==nil && state.response(r,on:tomorrow)?.done==false)
        state.answer(r,0);precondition(state.dueRule != nil)
        state.answer(r,0);precondition(state.dueRule==nil && state.response(r,on:tomorrow)?.done==true)
        state.now=shiftDay(tomorrow,1)
        precondition(state.dueRule != nil && state.response(r,on:state.now)==nil)
        print("OK: plans, grouping, actual completion, pause, recovery, graduation, undo, rules and date rollover")
        let testing=Store(demo:true)
        testing.book.showPrivate=true
        for kind in [Kind.journal,.note,.birthday,.meet,.expense,.location,.measure,.gift,.application,.focus,.boundary] {
            let m=Item(kind:kind,text:kind.rawValue,byMail:true)
            testing.add(m)
            precondition(testing.stream(2).contains{$0.id==m.id})
        }
        let key=UUID().uuidString
        testing.book.accounts=[key]
        testing.saveVoice(key,Voice(alias:"Diary",followed:true,route:.journal))
        let post=testing.stream(1).first{$0.kind == .journal}!
        precondition(post.actor==key)
        testing.update(post.id){$0.saved=true;$0.hidden=true}
        precondition(testing.stream(0).allSatisfy{$0.id != post.id} && testing.stream(4).contains{$0.id==post.id})
        testing.update(post.id){$0.hidden=false}
        testing.saveVoice(key,Voice(alias:"Diary",followed:true,muted:true,route:.journal))
        precondition(!testing.stream(1).contains{$0.id==post.id} && testing.stream(2).contains{$0.id==post.id})
        testing.replyTo(post.id,"Still thinking about it.")
        precondition(testing.stream(2).contains{$0.replyTo==post.id})
        testing.book.quiet=true
        precondition(testing.stream(0).allSatisfy{$0.special != "digest" && $0.kind != .task})
        let v1=FileManager.default.temporaryDirectory.appendingPathComponent("Migration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at:v1,withIntermediateDirectories:true)
        var legacy=Book.sample();legacy.name="Tester"
        legacy.entries.append(Item(kind:.journal,text:"private test"))
        let v1file=v1.appendingPathComponent("preview-v1.json")
        let snapshot=try JSONEncoder().encode(legacy)
        try snapshot.write(to:v1file)
        let migrated=Store(testFolder:v1)
        precondition(migrated.error == nil && migrated.book.name=="Tester" && migrated.tracks.count==4)
        precondition(migrated.book.entries.contains{$0.text=="private test"})
        let unmodified=try Data(contentsOf:v1file)
        precondition(unmodified==snapshot)
        migrated.book.accounts=[key]
        migrated.saveVoice(key,Voice(alias:"Diary",route:.journal))
        let recovered=Store(testFolder:v1)
        precondition(recovered.book.entries.count==migrated.book.entries.count && recovered.voice(key).route == .journal)
        print("OK: automatic routing, mute, favorites, feedback, replies, quiet mode, v1 to v2 migration")
        let bot=Store(demo:true)
        bot.book.modelOff=true
        func chat(_ msg:String)->String {
            bot.composer=msg;bot.send()
            precondition(bot.lastLine?.mine == false)
            return bot.lastLine!.text
        }
        print(chat("你好"))
        precondition(chat("上次送小林什么礼物？").contains("陶艺"))
        precondition(chat("再上一次").contains("山茶花"))
        precondition(chat("那一共多少钱").contains("613"))
        precondition(chat("今天还有什么安排").contains("修改简历"))
        let resume=bot.tasks.first{$0.english=="Edit résumé"}!
        let draft=chat("把简历挪到明天下午三点")
        print("DRAFT",draft)
        precondition(draft.contains("15:00") && bot.today.count==3)
        precondition(chat("改成晚上七点").contains("19:00"))
        _=chat("好")
        precondition(bot.item(resume.id)?.time=="19:00" && bot.today.count==2)
        _=chat("撤销")
        precondition(bot.today.count==3 && bot.item(resume.id)==resume)
        let n=bot.tasks.count
        print(chat("帮我记一下明天下午三点去图书馆"))
        precondition(bot.tasks.count==n && bot.thread.pending?.title=="去图书馆")
        _=chat("可以")
        precondition(bot.tasks.count==n+1 && bot.tasks.last?.time=="15:00")
        _=chat("今天有点累")
        precondition(!bot.book.quiet)
        _=chat("我只想说说")
        precondition(bot.thread.listening)
        let sample=#"{"current":{"time":"2026-12-19T09:15","temperature_2m":9.1,"apparent_temperature":6.2},"daily":{"time":["2026-12-19","2026-12-20"],"temperature_2m_max":[15.2,12],"temperature_2m_min":[6.5,3],"precipitation_probability_max":[71,45]}}"#
        let city=City.inText("上海")!
        bot.book.city=city
        bot.book.forecast=try Weather.parse(Data(sample.utf8),city,0)
        let report=chat("今天几度")
        precondition(report.contains("9°C") && report.contains("6°C"))
        precondition(chat("那穿什么").contains("伞"))
        _=chat("换一套");let chosen=bot.thread.outfit!
        _=chat("就存这套");_=chat("保存这套")
        let outfits=bot.book.entries.filter{$0.kind == .outfit}
        precondition(outfits.count==1 && outfits[0].text==chosen && outfits[0].cityName=="上海")
        let message="小林：明天下午三点交报告\nJo：收到\nMia：今天好累\nLin：后天10:00开会"
        let c=ClipText.parse(message,bot.now,false)
        print("IMPORT",c.map{($0.title,$0.time,$0.picked)})
        precondition(c.count==3 && c.filter(\.picked).count==2 && c.first?.time=="15:00")
        let n0=bot.tasks.count;bot.saveClip(c,mood:false,track:nil);bot.saveClip(c,mood:false,track:nil)
        precondition(bot.tasks.count==n0+2)
        let moods=ClipText.parse(message,bot.now,true)
        precondition(!moods.contains(where:{$0.picked}))
        bot.composer=message;bot.send()
        precondition(bot.panel == .capture && !bot.book.entries.contains{$0.text==message})
        print("OK: dialogue continuity, reschedule, undo, import, weather, outfits and deduplication")
        let life=Store(demo:true)
        life.book.modelOff=true
        func ask(_ raw:String)->String {
            life.composer=raw;life.send()
            let line=life.lastLine!.text
            print("CASE",raw,line)
            return line
        }
        precondition(life.rooms.count==8 && Set(Desk.all.map(\.id)).count==Desk.all.count)
        let peopleShortcuts=life.serviceDoors(.people).map(\.id)
        precondition(peopleShortcuts==["visit","birthday","gift","map"])
        for g in life.serviceGroups {
            let ids=life.serviceDoors(g).map(\.id)
            precondition(!ids.contains("want") && !ids.contains("meet") && !ids.contains("released"))
        }
        _=ask("我想买灰毛衣")
        precondition(life.thread.queued?.text=="灰毛衣" && life.records(.wish).isEmpty)
        _=ask("好")
        precondition(life.records(.wish).count==1)
        _=ask("买到了")
        precondition(life.records(.wish).first?.done==true && life.stream(0).contains{$0.actor=="later"})
        _=ask("撤销")
        precondition(life.records(.wish).first?.done==false)
        _=ask("加入衣柜 灰毛衣")
        _=ask("今天穿了灰毛衣")
        _=ask("今天穿了灰毛衣")
        precondition(life.records(.things).first?.file?.wears?.count==1)
        _=ask("昨天和阿宁吃饭了")
        _=ask("嗯")
        precondition(life.meetings("阿宁").count==1)
        precondition(ask("我和阿宁见过几次").contains("1 次"))
        _=ask("阿宁和月月认识")
        _=ask("是")
        precondition(life.connections("阿宁")==["月月"] && life.connections("月月")==["阿宁"])
        _=ask("我想认识米粒");_=ask("好")
        precondition(!life.names.contains("米粒"))
        _=ask("小红书视频 京都散步 http://xhslink.com/a/example，复制本条信息")
        _=ask("想和阿宁一起去")
        _=ask("01:23 河边的台阶")
        _=ask("标签 京都")
        precondition(life.records(.clips).count==1)
        let clip=life.records(.clips)[0]
        precondition(clip.file?.marker=="01:23 河边的台阶" && clip.person=="阿宁" && clip.file?.tag=="京都")
        _=ask("收藏 http://xhslink.com/a/example")
        precondition(life.records(.clips).count==1)
        _=ask("记账 午饭 26.50")
        precondition(life.records(.finance).first?.cents==2650 || life.records(.finance).contains{$0.cents==2650})
        _=ask("记录血糖 5.4 mmol/L");_=ask("好")
        precondition(life.records(.care).contains{$0.measure=="5.4"})
        precondition(!life.stream(2).contains{$0.confidential})
        _=ask("经验 这个牌子裤腰偏大")
        _=ask("第一次 一个人去看电影")
        life.refreshEdition();life.refreshEdition()
        precondition(life.book.entries.filter{$0.special=="edition"}.count==1)
        for key in ["taste","firsts","editions","lessons"] {
            precondition(life.stream(2).contains{$0.actor==key})
        }
        life.checkIn(force:true)
        precondition(life.thread.topic=="hello" && life.thread.source==clip.id)
        _=ask("下周再说")
        let n1=life.book.entries.count;life.checkIn(force:true)
        precondition(life.book.entries.count==n1)
        _=ask("我想认识新月");_=ask("好")
        let nextID=life.previousPlan("新月")!.id
        precondition(!life.names.contains("新月"))
        _=ask("和新月约了明天下午三点喝咖啡");_=ask("好")
        precondition(life.item(nextID)?.visitState == .date)
        _=ask("下次见新月想问问她的旅行");_=ask("好")
        precondition(life.item(nextID)?.pendingTopic.contains("旅行")==true)
        _=ask("今天和新月见面了");_=ask("好")
        precondition(life.meetings("新月").map(\.id)==[nextID] && life.names.contains("新月"))
        precondition(ask("下次见新月想问什么").contains("旅行"))
        life.markDiscussed(nextID)
        precondition(life.item(nextID)?.pendingTopic=="")
        _=ask("新月生日是3月17日");_=ask("好")
        precondition(life.withPerson("新月").contains{$0.kind == .birthday})
        _=ask("新月送了我一本书");_=ask("好")
        _=ask("我送给新月一束花");_=ask("好")
        precondition(ask("上次新月送了我什么").contains("一本书"))
        precondition(ask("上次送新月什么礼物").contains("一束花"))
        var given=Extraction(.gift);given.person="新月"
        precondition(given.rows(life.book.entries,en:false).count==1)
        given.giftSide=1
        precondition(given.rows(life.book.entries,en:false).first?.text=="一本书")
        precondition(ChatVoice.readable("好可爱。要不要我帮你拍张照？")=="好可爱。")
        print("OK: meetup stages, topic carryover, birthdays, separate gifts")
        var wanted=life.records(.wish).first{$0.file?.desk=="buy"}!
        wanted.done=true;wanted.cents=26300;life.saveRecord(wanted)
        life.fulfill(wanted,closet:true,ledger:true);life.fulfill(wanted,closet:true,ledger:true)
        precondition(life.book.entries.filter{$0.link==wanted.id}.count==2)
        let back=try JSONDecoder().decode(Book.self,from:JSONEncoder().encode(life.book))
        precondition(back.entries==life.book.entries)
        let export=Extraction(.clips).csv(life.book.entries,en:true)
        precondition(export.contains("01:23") && export.contains("http://xhslink.com/a/example"))
        try verifyFive()
        print("OK: portal, social links, wish lifecycle, wardrobe usage, deduplication, sources, proactive settings, privacy, stories, queries")
    }
}

@MainActor func verifyFive()throws{
    let tmp=FileManager.default.temporaryDirectory.appendingPathComponent("Life5-"+UUID().uuidString)
    let s=Store(testFolder:tmp)
    precondition(s.serviceGroups.prefix(2).map(\.rawValue)==[3,4])
    precondition(s.serviceDoors(.health).map(\.id)==["measure","symptom","doctor","mood"])
    precondition(s.shortWord("钱38午饭")==ShortWord(id:"expense",text:"午饭",amount:"38"))
    precondition(s.shortWord("钱这个东西真的很奇怪")==nil && s.shortWord("钱 38.708 买书")==nil)
    precondition(s.shortWord("pay 12.36 lunch")?.amount=="12.36")
    s.composer="钱38午饭";s.send()
    precondition(s.panel == .entry("expense",nil,"午饭") && s.seedPrice=="38" && s.records(.finance).isEmpty)
    s.panel=nil;s.quickSource=nil;s.composer=""
    var w=ProjectTool.preset(0,false)
    let customDay=FieldSpec(name:"第二次看房",type:4)
    w.fields.append(customDay);w.dateField=customDay.id
    w.alias="房";w.track=s.live.first!.id
    s.putTool(w)
    precondition(s.shortWord("房 三元桥")?.tool==w.id)
    let target=shiftDay(dayStart(s.now),3)
    let entry=Item(kind:.note,text:"三元桥",track:w.track,restricted:true,workspace:w.id,answers:[w.fields[0].id:"4200",customDay.id:ymd(target)])
    s.saveRecord(entry)
    let q=w.query(calendar:true)
    precondition(q.rows(s.book.entries,en:false)==[entry] && !s.visible(entry))
    precondition(q.csv(s.book.entries,en:false).contains("4200"))
    precondition(q.stamp(entry,year:2026)==target)
    precondition(!Extraction(.note).matches(entry,en:false))
    w.paused=true;s.putTool(w)
    precondition(s.activeTools.isEmpty && s.shortWord("房 三元桥")==nil && s.rowsFor(w.id).count==1)
    w.paused=false;s.putTool(w)
    if var t=s.track(w.track){t.pace = .rest;s.saveTrack(t,voice:Voice());precondition(s.activeTools.isEmpty);t.pace = .drive;s.saveTrack(t,voice:Voice())}
    let ex=Item(kind:.expense,text:"Dinner",person:"Jo",cents:8400,file:Detail(desk:"expense"),paid:16800,settled:false)
    s.add(ex);precondition(ex.outstanding==8400)
    s.update(ex.id){$0.settled=true};precondition(s.item(ex.id)?.cents==8400)
    s.toggleLink(entry.id,ex.id);precondition(s.related(entry).contains{$0.id==ex.id}==false)
    precondition(s.related(s.item(entry.id)!).contains{$0.id==ex.id} && s.related(s.item(ex.id)!).contains{$0.id==entry.id})
    s.toggleLink(ex.id,entry.id);precondition(s.related(s.item(ex.id)!).isEmpty)
    let past=Item(kind:.people,text:"见面",date:shiftDay(s.now,-3),person:"阿宁",stage:2,file:Detail(desk:"visit",topic:"问问京都"))
    var appt=Item(kind:.people,text:"Coffee",date:shiftDay(s.now,2),person:"阿宁",stage:1,file:Detail(desk:"visit"))
    let old=appt.date;s.add(past);s.add(appt)
    appt.date=shiftDay(s.now,1);s.saveRecord(appt)
    appt.date=s.now.addingTimeInterval(1800);s.saveRecord(appt)
    precondition(s.studio.alerts.count==1 && s.studio.alerts[0].before==old && s.hasHint)
    precondition(s.plannedGreeting(s.now) && s.lastLine!.text.contains("京都") && !s.hasHint)
    precondition(!s.plannedGreeting(s.now))
    s.send("laterMeet");precondition(!s.item(past.id)!.pendingTopic.isEmpty)
    var sub=Item(kind:.finance,text:"Music",cents:1800,file:Detail(desk:"subscription"),due:shiftDay(s.now,1))
    s.add(sub);s.refreshUpdates();s.refreshUpdates()
    precondition(s.studio.alerts.filter{$0.type=="renew"}.count==1 && s.hasHint)
    s.markSeen();s.refreshUpdates();precondition(!s.hasHint)
    sub.due=shiftDay(s.now,31);s.saveRecord(sub);s.refreshUpdates();precondition(!s.hasHint)
    var p=HealthPlan();p.level=[1,2,2];p.times=[1080,1080,1080];p.restUntil=shiftDay(s.now,7)
    s.studio.plan=p
    let t=shiftDay(dayStart(s.now),1).addingTimeInterval(18*3600)
    precondition(!s.plannedGreeting(t))
    p.restUntil=nil;s.studio.plan=p
    precondition(s.plannedGreeting(t) && s.thread.topic=="health1" && !s.plannedGreeting(t.addingTimeInterval(500)))
    precondition(s.plannedGreeting(t.addingTimeInterval(1850)) && !s.plannedGreeting(t.addingTimeInterval(3700)))
    s.setSlot(0,1,.health)
    let restored=Store(testFolder:tmp)
    precondition(restored.error==nil && restored.studio.tools==[w] && restored.dockChoices(0)[1] == .health)
    precondition(restored.item(entry.id)?.answers==entry.answers && restored.studio.plan==p)
    precondition(validPrice("1.01")==101 && validPrice("-1")==nil)
    let film=Item(kind:.note,text:"海街日记",file:Detail(desk:"film"))
    precondition(Extraction.media.matches(film,en:false) && !Extraction(.note).matches(film,en:false))
    precondition(Column.dueAmount.read(ex,false)=="84.00" && Column.dueAmount.read(s.item(ex.id)!,true)=="0.00")
    precondition(s.splitDinner("晚饭 168，我和阿宁平分，我先付")?.person=="阿宁")
    precondition(s.splitDinner("Dinner 18.01, split with Jo, I paid")?.outstanding==900)
    precondition(s.splitDinner("晚饭168，我和阿宁平分，我先付？")==nil)
    s.composer="晚饭 168，我和阿宁平分，我先付";s.send()
    precondition(s.thread.queued?.cents==8400 && s.lastLine?.restricted==true)
    s.send("yes");precondition(s.item(s.thread.source)?.outstanding==8400)
    s.setToolSlot(1,2,w.id);s.runSlot(1,2);precondition(s.panel == .screen(.custom(w.id)))
    w.paused=true;s.putTool(w);precondition(s.slotTool(1,2)==nil)
    w.paused=false;s.putTool(w);precondition(s.slotTool(1,2)==w)
    s.panel=nil
    let clips=(1...3).map{Item(kind:.clips,text:"京都 \($0)",file:Detail(desk:"link",tag:"京都"))}
    var secret=clips[2];secret.restricted=true
    precondition(!s.suggestGrouping([clips[0],clips[1],secret],Date()))
    for m in clips{s.add(m)}
    precondition(s.suggestGrouping(clips,Date()) && !s.suggestGrouping(clips,Date()))
    s.send("buildTogether")
    precondition(s.panel == .screen(.builder(nil,clips.map(\.id))))
    print("OK: 0.5 shortcuts, project fields, archive, CSV, balances, links, calendar, changes, prompts and restart")
}
