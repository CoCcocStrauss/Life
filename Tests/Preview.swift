import SwiftUI
import AppKit

// Standalone offline layout test. Render only a fresh sample store.
@main struct ScreenCheck {
    @MainActor static func main() throws {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory);app.finishLaunching()
        let folder=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let cases:[(String,Panel?,Int)]=[
            ("Me",nil,0),("Knowledge",.knowledge,0),("KnowledgeEN",.knowledge,0),("Erase",.erase,0),("EraseEN",.erase,0),
            ("Portal",nil,0),("Asthma",.screen(.family("measure")),2),("Mind",.screen(.family("measure")),3),
            ("Counseling",.desk("therapy"),0),("Weight",.screen(.family("measure")),0),("Glucose",.screen(.family("measure")),1),
            ("Wishes",.section(.wish),0),("Media",.screen(.family("media")),0),("Friends",.section(.people),0),
            ("Ledger",.section(.finance),0),("Applications",.list(.application),0),
            ("Closet",.screen(.family("closet")),0),("NewPiece",.entry("closet",nil,nil),0),
            ("ChatReview",nil,0),("ChatQuery",nil,0),("ChatResult",nil,0),("ChatHealth",nil,0),
            ("ChatReading",nil,0),("ChatReadingDone",nil,0),("ChatReadingEN",nil,0),
            ("ChatDiaryAskEN",nil,0),("ChatDiaryEN",nil,0),("ChatFollowEN",nil,0),
            ("ChatDiaryAsk",nil,0),("ChatDiary",nil,0),("ChatWish",nil,0),("ChatFollow",nil,0),("ChatBudget",nil,0),("ChatBatch",nil,0),("ChatStock",nil,0),("ChatLoss",nil,0),("ChatPages",nil,0),
            ("Inventory",.screen(.family("stock")),0),("Builder",.screen(.builder(nil,[])),0),("Tool",nil,0),("BlockDesign",nil,0),("BlockPreview",nil,0),("BlockPreviewEN",nil,0),
            ("Atlas",nil,0),("ChatTask",nil,0),("ChatTaskEN",nil,0),
            ("LedgerEN",.section(.finance),0),("MindEN",.screen(.family("measure")),3),
            ("AsthmaEN",.screen(.family("measure")),2),("MediaEN",.screen(.family("media")),0)
        ]
        var passed=true
        func verify(_ name:String,_ value:Bool){print(name,value);passed=passed && value}
        for (mode,panel,index) in cases{
            let en=mode.hasSuffix("EN")
            let width:CGFloat=en ? 340:393,height:CGFloat=en ? 620:790
            let rect=NSRect(x:0,y:0,width:width,height:height)
            let w=NSWindow(contentRect:rect,styleMask:[.borderless],backing:.buffered,defer:false)
            w.backgroundColor = .white;w.setFrameOrigin(NSPoint(x:-4000,y:20))
            let s=Store(demo:true)
            s.book.frequency=0;s.book.modelOff=true;s.book.en=en
            s.tab=1;s.panel=panel;s.studio.selectedMetric=index
            func say(_ text:String){s.composer=text;s.send()}
            if mode.hasPrefix("Chat") || mode=="Atlas" {
                s.tab=0;s.book.entries.removeAll{$0.kind == .chat};s.book.dialogue=nil
                if mode.hasPrefix("ChatReading") {
                    say(en ? "My blood glucose was 96 mg/dL at 8 pm yesterday after dinner":"昨晚九点半测的血糖 5.2 餐二吧？ 吃了面条")
                    if mode=="ChatReadingDone" {s.send("yes")}
                }else if mode.hasPrefix("ChatDiary") {
                    let note=en ? "I was the last to arrive after the exam. They’d saved the last slice of cake for me.":"考完试跑去吃饭，朋友竟然给我留了最后一块蛋糕。"
                    let user=Item(kind:.chat,text:note,mine:true,restricted:true)
                    s.add(user);s.enableCloud(true)
                    s.offline(note,Dialogue(lastMessage:user.id,anchor:user.id))
                    if mode=="ChatDiary" || mode=="ChatDiaryEN" {s.send("yes")}
                }else if mode=="ChatWish"{
                    say("我想买灰毛衣")
                }else if mode=="ChatFollowEN" {
                    say("Today run then dinner with friends");say("Save both");say("Budget 100")
                }else if mode=="ChatFollow" {
                    say("今天体育考试之后和朋友聚餐")
                    say("今天体育考试后要和朋友聚餐")
                    say("两件事都记");say("预算 100")
                }else if mode=="ChatBudget" {
                    say("明天先吃饭再看电影");say("两件都记");say("预算 100")
                }else if mode=="ChatBatch"{
                    say("明天寄书，后天去拿眼镜，周三去花市")
                }else if mode=="ChatStock" || mode=="ChatLoss" {
                    say("买了一盒卫生巾，28元")
                    if mode=="ChatLoss" {
                        s.send("yes");say("丢了一盒卫生巾");s.send("yes");s.toastText=""
                    }
                }else if mode=="ChatPages" {
                    for entry in [Item(kind:.places,text:"植物园",mine:true,file:Detail(desk:"go")),
                                  Item(kind:.care,text:"肩膀发紧",mine:true,file:Detail(desk:"symptom")),
                                  Item(kind:.care,text:"市立医院",mine:true,file:Detail(desk:"doctor")),
                                  Item(kind:.application,text:"设计实习",mine:true,stage:1)]{
                        let user=Item(kind:.chat,text:entry.text,mine:true)
                        s.add(user);s.saveFromChat(entry,Dialogue(lastMessage:user.id))
                    }
                }else if mode=="ChatHealth"{
                    say("体重 53.2 kg");s.send("yes")
                    say("记录哮喘 咳嗽、胸闷，缓解药1次");s.send("yes")
                    say("记录心理 紧绷，心悸");s.send("yes")
                    say("加入衣柜 白色短外套")
                }else{
                    s.add(Item(kind:.people,text:"咖啡",date:shiftDay(s.now,-53),person:"Elly",stage:2,file:Detail(desk:"visit")))
                    if !en {
                        say("今天和朋友吃饭了");say("好呀！具体朋友是 aa bb cc dd！")
                    }
                    if ["ChatQuery","ChatResult","Atlas"].contains(mode){
                        say("我和哪个朋友很久没见面了？")
                        if mode != "ChatQuery"{
                            s.send("yes");RunLoop.main.run(until:Date(timeIntervalSinceNow:0.68))
                            if mode=="Atlas",let m=s.lastLine{s.showReport(m)}
                        }
                    }else{
                        say(en ? "Tomorrow I need to buy flowers":"明天要和朋友吃饭")
                        if mode != "ChatReview" {s.send("yes")}
                    }
                }
            }
            if mode=="Inventory" {
                let m=Item(kind:.expense,text:"一盒卫生巾",date:s.now,cents:2800,file:Detail(desk:"expense",tag:"购物"))
                s.add(m);s.useSupply(m.id,lost:true);s.selectedStock=m.id;s.toastText=""
            }
            if mode.hasPrefix("Block") {
                var draft=ProjectTool.preset(12,en)
                draft.name=en ? "Series":"剧集"
                draft.addBlocks([ProjectTool.preset(6,en).fields[1]])
                draft.fields[3].name=en ? "Episode":"看到第几集"
                s.putTool(draft)
                s.panel = .screen(.builder(draft.id,[]))
            }
            if mode=="Tool" {
                var w=ProjectTool.preset(12,false);w.name="剧集";w.fields.append(FieldSpec(name:"看到第几集",type:6))
                s.putTool(w)
                let m=Item(kind:.note,text:"山间小事",workspace:w.id,answers:[w.fields[0].id:"4",w.fields[1].id:"在看",w.fields[3].id:"6"])
                s.saveRecord(m);s.panel = .screen(.custom(w.id))
            }
            if ["Me","Knowledge","KnowledgeEN","Erase","EraseEN"].contains(mode){s.tab=4}
            if mode.hasPrefix("Knowledge"){
                s.book.entries.append(Item(kind:.clips,text:en ? "Weekend pottery class":"周末陶艺课",date:s.now,file:Detail(desk:"board")))
                s.book.entries.append(Item(kind:.wish,text:en ? "Make my own ceramics":"想学陶艺",date:s.now,file:Detail(desk:"learn")))
                s.book.entries.append(Item(kind:.clips,text:en ? "Evening photo walks":"胶片摄影笔记",date:s.now,file:Detail(desk:"board")))
                s.book.entries.append(Item(kind:.clips,text:en ? "Photography books":"摄影书单",date:s.now,file:Detail(desk:"board")))
                s.knowledge.mode = .papers
            }
            let root=Dashboard().environmentObject(s).environment(\.locale,Locale(identifier:en ? "en_US":"zh_CN")).frame(width:width,height:height)
            let view=NSHostingView(rootView:root)
            view.frame=rect;w.contentView=view;w.orderFrontRegardless()
            RunLoop.main.run(until:Date(timeIntervalSinceNow:mode.hasPrefix("Chat") ? 1.2:0.45))
            view.layoutSubtreeIfNeeded();w.display()
            if mode.hasPrefix("BlockPreview") {tap(en ? 122:89,80);view.layoutSubtreeIfNeeded();w.display()}
            let bmp=view.bitmapImageRepForCachingDisplay(in:rect)!
            view.cacheDisplay(in:rect,to:bmp)
            try bmp.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(mode+".png"))
            func tap(_ x:CGFloat,_ y:CGFloat){
                for action in [NSEvent.EventType.leftMouseDown,.leftMouseUp] {
                    if let e=NSEvent.mouseEvent(with:action,location:NSPoint(x:x,y:height-y),modifierFlags:[],timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:w.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1){
                        w.sendEvent(e)
                    }
                    RunLoop.main.run(until:Date(timeIntervalSinceNow:0.13))
                }
            }
            switch mode{
            case "Me":
                tap(115,351);verify("Open Knowledge from Me",s.panel == .knowledge)
            case "Erase":
                tap(150,229);verify("Changing erase scope never erases",s.inUse && !s.book.entries.isEmpty && s.eraseReport==nil)
            case "Knowledge":
                tap(120,186);verify("Inspect sources without enabling searches",!s.knowledge.automatic && s.knowledgeJob==nil)
            case "Builder":
                tap(92,77)
                verify("Empty draft is local",s.studio.tools.isEmpty)
            case "BlockPreview","BlockPreviewEN":
                let tool=s.studio.tools.last!
                tap(en ? 294:350,181)
                verify("Preview does not save "+mode,s.rowsFor(tool.id).isEmpty && s.studio.tools.last==tool)
            case "ChatDiaryAsk":
                tap(272,604)
                verify("One tap journal",s.lastLine?.previewOrigin != nil && s.thread.undo?.saved.kind == .journal && !s.book.entries.contains{$0.mine && $0.text=="记到日记"})
            case "ChatDiary":
                tap(116,585)
                verify("Open live journal",s.panel == .task(s.thread.undo!.saved.id))
            case "ChatWish":
                tap(191,604)
                verify("One tap wish",s.thread.undo?.saved.kind == .wish && s.item(s.lastLine?.previewOrigin)?.receipt?.preview==s.lastLine?.id)
            case "ChatFollow":
                verify("Only dinner has budget",s.tasks.first{$0.text=="和朋友聚餐"}?.taskBudget==10000 && s.tasks.first{$0.text=="体育考试"}?.taskBudget==nil)
                tap(44,507)
                verify("Toggle dinner with budget",s.tasks.first{$0.text=="和朋友聚餐"}?.done==true)
            case "ChatBudget":
                tap(69,589)
                verify("Budget second choice",s.tasks.first{$0.text=="看电影"}?.taskBudget==10000 && s.tasks.first{$0.text=="吃饭"}?.taskBudget==nil)
            case "ChatStock":
                tap(95,606)
                verify("Opt out",s.thread.queued?.inventoryEnabled==false)
                tap(323,596)
                verify("Ledger only",s.thread.queued==nil && !s.inventory.contains{$0.supply?.name=="卫生巾"})
            case "ChatBatch":
                tap(38,558)
                verify("Skip middle",s.thread.review?.skipped.count==1)
                tap(320,545)
                verify("Batch chosen",s.tasks.contains{$0.text=="寄书"} && !s.tasks.contains{$0.text.contains("拿眼镜")})
            case "ChatReview":
                tap(318,599)
                verify("Confirm mini task",s.thread.pending==nil && s.thread.undo?.saved.kind == .task)
            case "ChatTask":
                let id=s.thread.undo?.saved.id
                tap(42,606)
                verify("Finish mini task",s.item(id)?.done==true)
            case "ChatQuery":
                tap(308,605)
                RunLoop.main.run(until:Date(timeIntervalSinceNow:0.7))
                verify("Confirm lookup",s.lastLine?.report?.gapDays==0)
            case "ChatResult":
                tap(100,611)
                verify("Open report",s.tab==3 && s.atlasMode==1)
            case "Tool":
                let tool=s.studio.tools.last!
                tap(349,263)
                verify("Counter",s.rowsFor(tool.id).first?.answers?[tool.fields[3].id]=="7")
                tap(350,184)
                verify("Rating",s.rowsFor(tool.id).first?.answers?[tool.fields[0].id]=="5")
                tap(349,222)
                verify("Next stage",s.rowsFor(tool.id).first?.answers?[tool.fields[1].id]=="看过")
            case "Inventory":
                let batch=s.inventory.first{$0.supply?.name=="卫生巾" && $0.lossValue==2800}?.id
                tap(327,331)
                verify("Stock undo",s.item(batch)?.stockEvents?.isEmpty==true && s.item(batch)?.lossValue==0)
            case "Asthma":
                tap(335,233);tap(194,542)
                verify("Asthma saved",s.breathDay(s.now)?.breathing?.clear==true)
            case "Mind":
                tap(195,481);tap(196,590)
                verify("Body only",s.book.entries.last{$0.kind == .mood}?.checkInMood?.sensations==[1])
            case "Media":
                let original=s.book.entries.first{$0.file?.desk=="film"}!
                tap(270,347);tap(340,495)
                let after=s.item(original.id)!
                verify("Rewatch",after.review?.past.last?.stars==3 && after.review?.past.last?.note==original.file?.note && after.review?.stars==0 && after.file?.note=="")
            case "Ledger":
                let before=s.totals(at:s.now).spent
                tap(247,507);tap(161,402);tap(339,536)
                verify("Ledger +38",s.totals(at:s.now).spent==before+3800)
            case "Friends":
                let before=s.meetings("阿宁").count;tap(191,406)
                verify("New meetup",s.meetings("阿宁").count==before+1)
            case "Applications":
                tap(161,302);verify("Job interview",s.book.entries.contains{$0.kind == .application && $0.text=="南岸工作室" && $0.stage==2})
            case "Wishes":
                tap(183,165);tap(197,219)
                verify("Wish realized",s.book.entries.first{$0.kind == .wish && $0.text=="短款羊毛大衣"}?.done==true)
            case "Portal":
                tap(70,102);verify("Metric route",s.panel == .screen(.family("measure")))
            default:break
            }
            print(mode)
            w.orderOut(nil);w.contentView=nil
        }
        if !passed {exit(1)}
    }
}
