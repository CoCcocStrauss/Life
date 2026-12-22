import SwiftUI
import AppKit

@main struct LifeShowcase {
    @MainActor static func main() throws {
        let app=NSApplication.shared
        app.setActivationPolicy(.accessory);app.finishLaunching()
        let folder=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let config=(try? JSONSerialization.jsonObject(with:Data(contentsOf:folder.deletingLastPathComponent().appendingPathComponent("story.json"))) as? [String:String]) ?? [:]
        func get(_ k:String,_ v:String)->String{config[k] ?? v}
        func wait(_ t:TimeInterval){RunLoop.main.run(until:Date(timeIntervalSinceNow:t))}
        let names=["01-Reading","02-Correction","03-Saved","04-Trend","05-Query","06-Ranked","07-Spending","08-Atlas","09-Plan","10-Review","11-ToDo","12-Done","13-DiaryAsk","14-DiarySaved","15-SupplyAsk","16-SupplySaved","17-Inventory","18-Loss","19-Ledger","20-Portal","21-Arrange","22-Tools","23-Blocks","24-Preview","25-Tracker","26-Knowledge","27-Evidence","28-Private","29-Memory","30-Recalled","31-Media","32-Friends","33-Catalog","34-Calendar","35-Tracks","36-Health","37-Diary","38-Applications","39-Wishlist","40-Source","41-HealthQuery","42-HealthAnswer","43-HealthAtlas","44-Home","45-Saves","46-TaskList","47-ProjectTable","48-Finance"]
        for (index,mode) in names.enumerated(){
            let n=index+1
            if let chosen=config["use"],!chosen.split(separator:",").contains(Substring(String(n))){continue}
            let width=CGFloat(Double(get("width\(n)",get("width","393"))) ?? 393)
            let height=CGFloat(Double(get("height\(n)",get("height","800"))) ?? 800)
            let rect=NSRect(x:0,y:0,width:width,height:height)
            let w=NSWindow(contentRect:rect,styleMask:[.borderless],backing:.buffered,defer:false)
            w.backgroundColor = .white;w.setFrameOrigin(NSPoint(x:-4000,y:20))
            let s=Store(demo:true,personal:true)
            s.book.frequency=0;s.book.modelOff=true;s.book.en=true;s.book.name="June";s.book.chapter="A year in photographs"
            s.book.automaticFiling=true;s.book.rules=[];s.book.quiet=false
            let now=Date()
            s.now=now
            func day(_ ago:Int,_ hr:Int=10,_ min:Int=0)->Date{Calendar.current.date(bySettingHour:hr,minute:min,second:0,of:shiftDay(now,-ago))!}
            let photo=Track(name:"Street photography",icon:"camera",since:day(89))
            let school=Track(name:"Design studio",icon:"pencil",pace:.keep,since:day(185))
            let press=Track(name:"First photo book",icon:"book",pace:.explore,since:day(25))
            s.book.tracks=[photo,school,press]
            func add(_ e:Item){s.add(e)}
            func chat(_ text:String,_ mine:Bool=false,_ time:String=""){if !text.isEmpty {add(Item(kind:.chat,text:text,time:time,mine:mine))}}
            func say(_ text:String){s.composer=text;s.send();wait(0.05)}
            func ok(){s.send("yes");wait(0.12)}
            func log(_ title:String,_ desk:String,_ kind:Kind,_ ago:Int,_ note:String="",_ tag:String=""){add(Item(kind:kind,text:title,date:day(ago),mine:true,file:Detail(desk:desk,note:note,tag:tag)))}
            let pin=Item(kind:.task,text:"Edit the first spread",time:"20:00",track:photo.id,planned:day(0))
            for (i,title) in ["Mail the proof","Choose a cover","Write captions","Contact the lab","Scan the negatives","Collect the rolls","Meet Mia"].enumerated(){
                var task=Item(kind:.task,text:title,date:day(i+1),done:true,track:photo.id,planned:day(i+1))
                task.completed=day(i+1,i==4 ? 13:19);add(task)
            }
            add(Item(kind:.task,text:"Call the studio",time:"09:30",done:true,track:school.id,planned:day(0)))
            add(pin);s.selected=pin.id
            func history(){
                for (i,num) in [111,106,114,109,103,108].enumerated(){
                    add(Item(kind:.measure,text:"Glucose",date:day(6-i,20),time:"20:00",category:"after",measure:String(num),reading:ReadingDetail(suppliedTime:true),unit:"mg/dL"))
                }
            }
            func reading(_ stage:Int){
                history()
                chat(get("g1","Dinner was a little later than usual."),true,"19:42")
                chat(get("g2","How was the walk home?"))
                chat(get("g3","Good. We took the long way by the river."),true)
                chat(get("g4","That sounds like a good end to the day."))
                say(get("glucose","My blood glucose was 104 mg/dL at 8 pm today after dinner."))
                if stage==2 || stage>=3 && get("correct","no")=="yes"{say(get("corrected","Actually, it was 106 mg/dL."))}
                if stage>=3 {ok()}
                s.toastText=""
            }
            func people(){
                let outings:[(Int,String,String,Int)]=[(1,"Mia","Dinner at Lido",12800),(4,"Leo","Sunday market",4600),(8,"Mia","Coffee at Finch",3200),(16,"Mia","Museum tickets",8000),(28,"Ada","Lunch at West",5500),(33,"Leo","Jazz night",9800),(45,"Mia","Ferry ride",3600),(62,"Mia","Dinner at Moss",10400),(70,"Ada","Tea at Noon",4000),(85,"Leo","Train tickets",6900),(103,"Mia","Photo walk",2000)]
                for (ago,person,title,value) in outings.reversed(){
                    let visit=Item(kind:.people,text:title,date:day(ago),person:person,stage:2,file:Detail(desk:"visit",place:title))
                    add(visit)
                    add(Item(kind:.expense,text:title,date:day(ago),person:person,cents:value,file:Detail(desk:"expense",tag:"Outings"),tied:[visit.id]))
                }
                for name in ["Mia","Leo","Ada","Zoe","Ellis"]{add(Item(kind:.people,text:name,date:day(110),person:name,file:Detail(desk:"profile",closeness: name=="Mia" ? 2:1)))}
            }
            func library(){
                for (i,t) in ["Photographing a city in the rain","The shadows of Kyoto","A field guide to blue hour","Street portraits on film","The quiet side of Tokyo"].enumerated(){log(t,"board",.clips,i+1,"","Photography")}
                log("Print a book of my street photos","learn",.wish,9,"","Photography")
                log("A guide to hand stitching","board",.clips,3,"","Bookbinding")
                log("How to fold a signature","board",.clips,6,"","Bookbinding")
                log("Bind a small edition by hand","learn",.wish,8,"","Bookbinding")
                log("Wheel throwing for beginners","board",.clips,8,"","Ceramics")
                log("Make a blue cup","try",.wish,2,"","Ceramics")
                log("Window seats","board",.clips,10,"","Quiet corners")
                log("Side streets at dusk","board",.clips,7,"","Quiet corners")
                s.knowledge.mode = .papers
                s.knowledge.subscriptions=["Bookbinding"]
            }
            func project()->ProjectTool{
                var t=ProjectTool.preset(12,true)
                t.name="Film rolls";t.track=photo.id
                t.fields[0].name="Rating";t.fields[1].name="Stage";t.fields[1].options="Shooting, Developed, Scanned, Printed"
                t.addBlocks([ProjectTool.preset(6,true).fields[1]])
                t.fields[3].name="Frames"
                t.fields[2].name="Location";t.fields[2].onFront=true
                s.putTool(t)
                for (i,a) in [["Rain on glass","5","Printed","Canal Street","36"],["After hours","4","Scanned","Old Town","24"],["Last light","5","Developed","Rose Hill","36"],["Morning ferry","3","Shooting","South Pier","18"]].enumerated(){
                    let answers=Dictionary(uniqueKeysWithValues:t.fields.enumerated().map{($0.element.id,a[$0.offset+1])})
                    add(Item(kind:.note,text:a[0],date:day(4-i),mine:true,workspace:t.id,answers:answers))
                }
                return t
            }
            s.tab=0
            switch n {
            case 1...4,41...43:
                reading(n)
                if n==4{s.tab=1;s.studio.selectedMetric=1;s.panel = .screen(.family("measure"))}
                if n>40 {
                    say(get("healthQuery","What was my average glucose this week?"))
                    if n>41 {ok();wait(0.92)}
                    if n==43,let m=s.lastLine{s.showReport(m)}
                }
            case 5...8:
                people()
                chat(get("a1","It feels like I see Mia every weekend."),true,"14:20")
                chat(get("a2","Want to check your meetup history?"))
                say(get("query","Who did I meet most in the last six months?"))
                if n>5{ok();wait(0.92)}
                if n>6{say(get("follow","How much did I spend with her?"));ok();wait(0.92)}
                if n==8,let m=s.lastLine{s.showReport(m)}
            case 9...12,46:
                chat(get("t1","The prints are finally ready."),true,"09:15")
                chat(get("t2","All three rolls?"))
                chat(get("t3","Yes! I want to see how the night shots came out."),true)
                chat(get("t4","I’m curious about the one through the train window."))
                if n==9{say(get("plan","Tomorrow run then dinner with friends"));say("Save both");say("Budget 100")}
                else {
                    say(get("todo","Tomorrow I need to pick up the negatives"))
                    if n>10{ok()}
                    if n==12,let row=s.thread.undo?.saved{s.finishInChat(row)}
                    if n==46{s.panel = .list(.task)}
                }
            case 13...14:
                chat("Did the prints turn out the way you hoped?",false,"18:45")
                let text=get("diary","One frame came out almost black. Then I noticed my own reflection in the train window. It’s the only one I want to print twice.")
                let user=Item(kind:.chat,text:text,mine:true,restricted:true);add(user)
                s.offline(text,Dialogue(lastMessage:user.id,anchor:user.id))
                if n==14{ok()}
            case 15...19,48:
                let title=get("stock","3 packs of batteries")
                let m=Item(kind:.expense,text:title,date:day(0,14),mine:true,cents:5400,file:Detail(desk:"expense",tag:"Shopping"),inventoryEnabled:true)
                if n<17{
                    chat("I’m sorting the gear for our photo walk.",true,"13:47")
                    chat("Anything missing from the camera bag?")
                    let user=Item(kind:.chat,text:"I bought 3 packs of batteries for ¥54.",mine:true,restricted:true);add(user)
                    s.saveFromChat(m,Dialogue(lastMessage:user.id),ask:true)
                    if n==16 {ok()}
                }else{
                    people()
                    for (i,x) in ["4 packs of tissues","2 packs of soap","2 packs of toothpaste"].enumerated(){add(Item(kind:.expense,text:x,date:day(i+3),cents:[1200,2400,3000][i],file:Detail(desk:"expense",tag:"Home")))}
                    add(m)
                    s.tab=1
                    if n==17 || n==18{
                        if n==18{s.useSupply(m.id,lost:true)}
                        s.selectedStock=m.id;s.panel = .screen(.family("stock"))
                    } else {
                        s.studio.wallets=[MoneyAccount(name:"Everyday",opening:560000),MoneyAccount(name:"Savings",opening:1200000)]
                        add(Item(kind:.finance,text:"Monthly budget",cents:300000,file:Detail(desk:"budget")))
                        s.panel = .section(.finance)
                    }
                }
            case 20...25,47:
                s.tab=1
                let tool=project()
                var q=Extraction(.people);q.name="Meetups by month"
                var a=Extraction(.measure);a.name="After dinner"
                var b=Extraction(.expense);b.name="Studio expenses"
                s.book.views=[q,a,b];s.studio.pinned=[b.id]
                if n==21{s.panel = .layout(nil)}
                if n==22{s.panel = .screen(.studio)}
                if [23,24].contains(n){s.panel = .screen(.builder(tool.id,[]))}
                if n==25{s.panel = .screen(.custom(tool.id))}
                if n==47{s.table=tool.query();s.tab=3}
            case 26...30,40,45:
                people();library();s.tab=4;s.panel = .knowledge
                if n==29 || n==30{
                    s.tab=0;s.panel=nil
                    say(n==29 ? "What do you know about me?" : "Show me bookbinding in my knowledge base.")
                }
                if n==45{s.tab=1;s.panel = .section(.clips)}
            case 31:
                for (i,x) in [["Perfect Days","Wim Wenders","5","The light through the leaves."],["After Yang","Kogonada","4","Who holds on to a memory?"],["Past Lives","Celine Song","5","The long walk home."]].enumerated(){
                    add(Item(kind:.note,text:x[0],date:day(i+1),file:Detail(desk:"film",note:x[3]),review:WorkReview(by:x[1],status:2,favorite:i==0,stars:Int(x[2])!)))
                }
                s.tab=1;s.panel = .screen(.family("media"))
            case 32:people();s.tab=1;s.panel = .section(.people)
            case 33:history();people();library();_=project();s.tab=3;s.panel = .screen(.dataCatalog)
            case 34:history();people();library();_=project();s.tab=3
            case 35:s.tab=4;s.panel = .tracks
            case 36:s.tab=1;s.panel = .screen(.health)
            case 37:
                for (i,title) in ["The last train home","A walk along the canal","A table by the window","Monday in the studio","An afternoon in the darkroom","First frost"].enumerated(){log(title,"journal",.journal,i)}
                s.tab=1;s.panel = .list(.journal)
            case 38:
                for (i,x) in ["Field Studio","North Editions","Index Press","Folio Studio","Aperture Lab"].enumerated(){
                    add(Item(kind:.application,text:x,date:day(i+1),stage:i%4,due:day(-i-1)))
                }
                s.tab=1;s.panel = .list(.application)
            case 39:library();s.tab=1;s.panel = .section(.wish)
            case 44:people();library();s.tab=2
            default:break
            }
            let root=Dashboard().environmentObject(s).environment(\.locale,Locale(identifier:"en_US")).frame(width:width,height:height)
            let view=NSHostingView(rootView:root)
            view.frame=rect;w.contentView=view;w.orderFrontRegardless()
            wait(s.tab==0 ? 1.05:0.46)
            func tap(_ x:CGFloat,_ y:CGFloat){
                for action in [NSEvent.EventType.leftMouseDown,.leftMouseUp]{
                    if let e=NSEvent.mouseEvent(with:action,location:NSPoint(x:x,y:height-y),modifierFlags:[],timestamp:ProcessInfo.processInfo.systemUptime,windowNumber:w.windowNumber,context:nil,eventNumber:1,clickCount:1,pressure:1){
                        w.sendEvent(e)
                    }
                    wait(0.15)
                }
                wait(0.28)
            }
            let taps=[24:"130,78",27:"112,137",28:"105,280",40:"110,184",31:"176,83",48:"340,78"]
            for t in get("tap\(n)",taps[n] ?? "").split(separator:";"){
                let pts=t.split(separator:",").compactMap{Double($0)}
                if pts.count==2{tap(pts[0],pts[1])}
            }
            view.layoutSubtreeIfNeeded();w.display()
            let bmp=view.bitmapImageRepForCachingDisplay(in:rect)!
            view.cacheDisplay(in:rect,to:bmp)
            try bmp.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(mode+".png"))
            print(mode,bmp.pixelsWide,bmp.pixelsHigh,s.lastLine?.display(true).prefix(70) ?? "-",s.thread.topic)
            w.orderOut(nil);w.contentView=nil
        }
    }
}
