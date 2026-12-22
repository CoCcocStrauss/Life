import SwiftUI
import AppKit

let ink = Color(white:0.085)
let sub = Color(white:0.325)
let ground = Color(red:0.955, green:0.955, blue:0.949)
let line = Color(white:0.823)
let input = URL(fileURLWithPath:CommandLine.arguments[1])
let output = URL(fileURLWithPath:CommandLine.arguments[2])
let files = try! FileManager.default.contentsOfDirectory(at:input,includingPropertiesForKeys:nil)
func shot(_ n:Int) -> NSImage {
    let prefix=String(format:"%02d-",n)
    return NSImage(contentsOf:files.first{$0.lastPathComponent.hasPrefix(prefix)}!)!
}
struct Mark:View{
    var body:some View{
        Canvas{c,_ in
           var p=Path()
           p.move(to:.init(x:1,y:12))
           p.addLine(to:.init(x:2,y:3))
           p.addQuadCurve(to:.init(x:4,y:2),control:.init(x:2,y:1))
           p.addLine(to:.init(x:8,y:5))
           p.addQuadCurve(to:.init(x:16,y:5),control:.init(x:12,y:4))
           p.addLine(to:.init(x:20,y:2))
           p.addQuadCurve(to:.init(x:22,y:3),control:.init(x:22,y:1))
           p.addLine(to:.init(x:23,y:12))
           p.addCurve(to:.init(x:1,y:12),control1:.init(x:24,y:25),control2:.init(x:0,y:25))
           c.fill(p,with:.color(ink))
           for x in [7,15]{c.fill(Path(roundedRect:CGRect(x:x,y:10,width:2,height:4),cornerRadius:1),with:.color(.white))}
        }.frame(width:24,height:23).scaleEffect(1.26).frame(width:32,height:31)
    }
}
struct Step {
    let id:Int
    let label:String
    let hint:String
    init(_ id:Int,_ label:String,_ hint:String=""){self.id=id;self.label=label;self.hint=hint}
}
struct Board {
    let name:String
    let area:String
    let title:String
    let caption:String
    let steps:[Step]
    init(_ name:String,_ area:String,_ title:String,_ caption:String,_ steps:Step...){
        self.name=name;self.area=area;self.title=title;self.caption=caption;self.steps=steps
    }
}
struct Screen:View {
    var id:Int
    var w:CGFloat
    var body:some View{
        let sh=RoundedRectangle(cornerRadius:22,style:.continuous)
        Image(nsImage:shot(id)).resizable().interpolation(.high)
        .frame(width:w,height:w*800/393)
        .background(Color.white).clipShape(sh)
        .overlay(sh.strokeBorder(Color.black.opacity(0.125),lineWidth:1))
    }
}
struct Stamp:View{
    var area:String
    var body:some View {
        HStack(spacing:12) {
            Mark()
            Text("Life").font(.system(size:25,weight:.bold)).tracking(-0.8)
            Text("/").font(.system(size:22,weight:.regular)).foregroundStyle(Color.gray).padding(.horizontal,3)
            Text(area).font(.system(size:21,weight:.medium)).foregroundStyle(sub)
        }
    }
}
struct BoardView:View {
    let data:Board
    var width:CGFloat{ data.steps.count==4 ? 354 : 388}
    var space:CGFloat{ data.steps.count==4 ? 28:46 }
    var body:some View{
        VStack(alignment:.leading,spacing:0){
            HStack(alignment:.center){
                Stamp(area:data.area)
                Spacer()
                Text("0.6.1   /   R5").font(.system(size:15,weight:.medium,design:.monospaced)).foregroundStyle(sub)
            }
            Text(data.title).font(.system(size:49,weight:.semibold)).tracking(-1.8).padding(.top,24)
            Text(data.caption).font(.system(size:22,weight:.regular)).foregroundStyle(sub).padding(.top,6)
            HStack(alignment:.top,spacing:space){
                ForEach(Array(data.steps.enumerated()),id:\.0){index,step in
                    VStack(alignment:.leading,spacing:0){
                        HStack(spacing:11){
                            Text("0\(index+1)").font(.system(size:16,weight:.medium,design:.monospaced)).foregroundStyle(sub)
                            Text(step.label).font(.system(size:21,weight:.semibold)).tracking(-0.5)
                            Spacer()
                            if index<data.steps.count-1 {
                                Image(systemName:"arrow.right").font(.system(size:18,weight:.medium)).foregroundStyle(sub)
                            }
                        }.frame(width:width)
                        Screen(id:step.id,w:width).padding(.top,15)
                        if !step.hint.isEmpty{
                            Text(step.hint).font(.system(size:17,weight:.regular)).foregroundStyle(sub).lineSpacing(3).fixedSize(horizontal:false,vertical:true).frame(width:width,alignment:.leading).padding(.top,13)
                        }
                    }
                }
            }.padding(.top,39)
        }.fixedSize().padding(.horizontal,54).padding(.top,37).padding(.bottom,45)
        .foregroundStyle(ink).background(ground)
    }
}
struct Topic:View {
    var name:String
    var count:Int
    var note:String
    var icon:String
    init(_ name:String,_ count:Int,_ note:String,_ icon:String){self.name=name;self.count=count;self.note=note;self.icon=icon}
    var body:some View{
        HStack(spacing:9){
            Text(name).font(.system(size:21,weight:.medium)).frame(width:146,alignment:.leading)
            HStack(spacing:5){
                ForEach(0..<6,id:\.self){n in
                    RoundedRectangle(cornerRadius:2.8).fill(n<count ? ink:Color.black.opacity(0.09)).frame(width:18,height:22)
                }
            }
            Text("\(count)").font(.system(size:19,weight:.medium,design:.monospaced)).padding(.leading,6)
            Spacer(minLength:15)
            if !icon.isEmpty{Image(systemName:icon).font(.system(size:16))}
            Text(note).font(.system(size:17)).foregroundStyle(sub)
        }
    }
}
struct Holology:View{
    var body:some View{
        HStack(alignment:.top,spacing:34){
            VStack(alignment:.leading,spacing:0) {
                Stamp(area:"Personal knowledge")
                Text("Holology").font(.system(size:76,weight:.semibold)).tracking(-4.5).padding(.top,31)
                Text("What do my saves say about me?").font(.system(size:28,weight:.medium)).tracking(-0.6).padding(.top,5)
                Text("A small photo book takes shape across saved guides, a wish and a question in Master.").font(.system(size:22)).lineSpacing(4).foregroundStyle(sub).fixedSize(horizontal:false,vertical:true).padding(.top,13)
                Spacer()
                HStack{
                    Text("13 records").font(.system(size:22,weight:.semibold))
                    Spacer()
                    Text("Last 90 days").font(.system(size:18)).foregroundStyle(sub)
                }.padding(.bottom,18)
                Rectangle().fill(line).frame(height:1)
                VStack(spacing:20){
                    Topic("Photography",6,"","")
                    Topic("Bookbinding",3,"Following","pin")
                    Topic("Ceramics",2,"","")
                    Topic("Quiet corners",2,"Local only","lock")
                }.padding(.vertical,23)
                Rectangle().fill(line).frame(height:1)
                Spacer()
                VStack(alignment:.leading,spacing:15){
                    Text("Inside Bookbinding").font(.system(size:22,weight:.semibold))
                    ForEach(["A guide to hand stitching","How to fold a signature","Bind a small edition by hand"],id:\.self){title in
                        HStack(spacing:11){
                            Image(systemName:title.hasPrefix("Bind") ? "heart":"bookmark").font(.system(size:17)).frame(width:22)
                            Text(title).font(.system(size:19))
                            Spacer()
                            Text(title.hasPrefix("Bind") ? "Wish":"Saved").foregroundStyle(sub).font(.system(size:17))
                        }
                    }
                }
            }.frame(width:496).padding(.trailing,32).padding(.vertical,7)
            VStack(alignment:.leading,spacing:17){
                Text("Trace the sources").font(.system(size:21,weight:.semibold))
                Screen(id:27,w:389)
            }
            VStack(alignment:.leading,spacing:17){
                Text("Recall them in Master").font(.system(size:21,weight:.semibold))
                Screen(id:30,w:389)
            }
        }.frame(height:840).padding(.horizontal,55).padding(.vertical,50).foregroundStyle(ink).background(ground)
    }
}
@main struct Publication {
    @MainActor static func encode<V:View>(_ view:V,_ name:String) throws {
        let renderer=ImageRenderer(content:view.environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US")))
        renderer.scale=2
        let rep=NSBitmapImageRep(cgImage:renderer.cgImage!)
        try rep.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(name+".png"))
        print(name,rep.pixelsWide,rep.pixelsHigh)
    }
    @MainActor static func main() throws{
        _=NSApplication.shared
        try encode(Holology(),"02-Holology")
        let collection=[
            Board("01-Master-Glucose","Master / Metrics","From a message to a glucose chart","A correction changes the pending reading. Only the confirmed value appears in the seven-day trend.",
                  Step(1,"Review the reading"),Step(2,"Correct it in chat"),Step(3,"Save 106 mg/dL"),Step(4,"See the week")),
            Board("03-Manage-Tools","Portal","Manage Tools","Pin a frequent query, arrange the sections and give a project its own place in Portal.",
                  Step(20,"Portal"),Step(21,"Pins and sections"),Step(22,"Project tools"),Step(25,"Film rolls")),
            Board("04-Build-a-Tracker","Portal / Projects","A tool for a roll of film","Four fields follow each roll from the first frame to the final print. The same entries open in Atlas.",
                  Step(23,"Choose the fields"),Step(24,"Try the controls"),Step(25,"Update a roll"),Step(47,"Compare rolls")),
            Board("05-Atlas-Outings","Master / Atlas","Who did I see most often?","Master remembers who “her” refers to. Atlas shows the six payments behind the answer.",
                  Step(5,"Confirm the search"),Step(7,"Ask a follow-up"),Step(8,"Check the ¥400 total")),
            Board("06-Supplies","Master / Portal","One purchase, two records","Three packs of batteries cost ¥54. Losing one leaves two in stock and shows a loss of ¥18.",
                  Step(15,"Include inventory"),Step(19,"Check the purchase"),Step(17,"See three in stock"),Step(18,"Mark one lost")),
            Board("07-Inline-Task","Master / Tasks","A task you can finish in chat","An errand becomes a task with a due date. The same message holds the checkmark and the result.",
                  Step(10,"Review tomorrow’s task"),Step(11,"Keep it in the conversation"),Step(12,"Check it off")),
            Board("09-Weekly-Average","Master / Atlas","What was my seven-day average?","Seven after-dinner readings average 108.14 mg/dL. Open the result to check the date and value of each one.",
                  Step(41,"Review the date range"),Step(42,"Read the answer"),Step(43,"Check all seven entries")),
            Board("10-Master-Receipts","Master","Three things worth keeping","A task you can finish, a passage you can reopen and a purchase that updates inventory.",
                  Step(11,"Tick off an errand"),Step(14,"Read a journal entry"),Step(16,"Check the quantity")),
            Board("08-Knowledge","Knowledge / Master","The records behind a memory","Open an interest to see its sources. The lock marks a topic that stays on this device.",
                  Step(26,"Recent interests"),Step(40,"Open Photography"),Step(28,"Check a private topic"),Step(29,"Ask what Master knows"))
        ]
        for b in collection {try autoreleasepool {try encode(BoardView(data:b),b.name)}}
    }
}
