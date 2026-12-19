import SwiftUI

struct LibraryDoors:View{
    @EnvironmentObject var s:Store
    var body:some View{
        HStack(spacing:0){
            ForEach([Kind.clips,.wish,.places]){k in
                Button{s.push(.section(k))}label:{ToolFace(k.areaSymbol,k.serviceTitle(s.en))}
                .contextMenu{Button(s.tr("新增","New")){s.openTool(.named(k == .wish ? "buy":k == .clips ? "link":"go"),create:true)}}
            }
            Button{s.push(.screen(.family("media")))}label:{ToolFace("books.vertical",s.tr("书影音","Media"))}
        }
    }
}
struct LibraryPage:View{
    @EnvironmentObject var s:Store
    var body:some View{
        let list=s.book.entries.filter{[Kind.clips,.places,.wish].contains($0.kind) || $0.file?.desk.isMedia==true}.sorted{$0.date>$1.date}
        ScrollView{
            LibraryDoors().padding(.vertical)
            Line5(icon:"square.stack.3d.up",text:s.tr("整理收藏","Organize saves")){s.push(.screen(.snippets))}
            LazyVStack(spacing:0){ForEach(list){m in CabinetRow(m:m)}}
        }
    }
}
extension Item{
    var outstanding:Int {max(0,(paid ?? 0)-(cents ?? 0))}
    var balance:Bool {kind == .expense && outstanding>0}
}
func validPrice(_ v:String)->Int?{
    guard v.clean.match(#"^\d{1,10}([.,]\d{1,2})?$"#) != nil,let a=Double(v.clean.replacingOccurrences(of:",",with:".")) else{return nil}
    return Int((a*100).rounded())
}
struct FamilyView:View{
    @EnvironmentObject var s:Store
    let id:String
    @State var selected=0
    @State var find=""
    @State var month=Date()
    @State var finished=false
    var keys:[String]{Family.sets[id] ?? [id]}
    var key:String{keys.indices.contains(selected) ? keys[selected]:keys[0]}
    var list:[Item]{
        let k=Desk.named(key)
        let all=s.book.entries.filter{m in
            let match=key=="balances" ? m.balance && (m.settled==true)==finished : k.matches(m) || (key=="medicine" && m.regimen?.isEmpty==false)
            if ["expense","income","budget"].contains(key) && !Calendar.current.isDate(m.date,equalTo:month,toGranularity:.month){return false}
            return match && (find.clean.isEmpty || m.searchKey.localizedCaseInsensitiveContains(find))
        }
        if key=="subscription"{return all.sorted{($0.due ?? .distantFuture)<($1.due ?? .distantFuture)}}
        return all.sorted{$0.date>$1.date}
    }
    func add(){
        if key=="balances"{s.push(.entry("expense",nil,nil))}
        else{s.openTool(.named(key),create:true)}
    }
    var body:some View{
        let entries=list
        VStack(spacing:8){
            ToolStrip(titles:keys.count>1 ? keys.map(segment):[],choice:$selected,find:$find){
                IconKey("plus",s.tr("新增","Add"),17){add()}
            }
            if ["expense","income","budget"].contains(key){
                HStack{
                    IconKey("chevron.left",s.tr("上月","Earlier"),13){move(-1)}
                    Spacer();Text(month.formatted(.dateTime.year().month().locale(Locale(identifier:s.en ? "en_US":"zh_CN"))));Spacer()
                    IconKey("chevron.right",s.tr("下月","Later"),13){move(1)}
                }
            }
            if key=="balances"{
                ToolModes(titles:[s.tr("待收","Open"),s.tr("已结清","Settled")],choice:Binding(get:{finished ? 1:0},set:{finished=$0==1}))
            }
            ScrollView{
                LazyVStack(alignment:.leading,spacing:0){
                    if id=="closet" {
                        Line5(icon:"bubble.left",text:s.tr("今天穿什么","What should I wear?"),value:"Master"){s.panel=nil;s.tab=0;s.editKind = .chat;s.composer=s.tr("今天穿什么","What should I wear today?");s.send()}
                    }
                    if ["expense","income","balances"].contains(key){
                        let total=entries.reduce(0){$0+(key=="balances" ? $1.outstanding:($1.cents ?? 0))}
                        Text("¥ "+money(total)).font(.system(size:25,weight:.medium)).monospacedDigit().padding(.vertical,12)
                        if key=="expense"{
                            let paid=entries.compactMap{$0.paid ?? $0.cents}.reduce(0,+)
                            Text(s.tr("实际付款  ¥ ","Paid  ¥ ")+money(paid)).font(.caption).foregroundStyle(Color.sub).padding(.bottom,12)
                        }
                        Color.clear.frame(height:12)
                    }
                    if entries.isEmpty{EmptyMark()}
                    ForEach(entries){m in
                        if key=="budget",let limit=m.cents{
                            let used=s.book.entries.filter{$0.kind == .expense && ($0.file?.tag.folded==m.text.folded || m.text=="全部" || m.text.lowercased()=="all") && Calendar.current.isDate($0.date,equalTo:month,toGranularity:.month)}.compactMap(\.cents).reduce(0,+)
                            HStack{ProgressView(value:min(1,Double(used)/Double(max(limit,1))));Text("¥"+money(used)).font(.caption)}.padding(.top,10)
                        }
                        if key=="balances"{
                            HStack{
                                Button{s.editRecord(m)}label:{VStack(alignment:.leading,spacing:5){Text(m.person);Text(m.display(s.en)).foregroundStyle(Color.sub).font(.caption)};Spacer();Text("¥"+money(m.outstanding))}
                                IconKey(finished ? "checkmark.circle.fill":"circle",s.tr("结清","Settle"),17){s.update(m.id){$0.settled = !finished}}
                            }.frame(minHeight:58)
                            Color.clear.frame(height:12)
                        }else{
                            CabinetRow(m:m)
                            if key=="medicine",let v=m.regimen{Text(v).font(.caption).padding(.vertical,7)}
                        }
                    }
                }
            }
        }.onAppear{selected=s.familySelection[id] ?? 0}
        .onChange(of:selected){_,choice in s.familySelection[id]=choice;find=""}
    }
    func segment(_ k:String)->String{
        if k=="symptom"{return s.tr("感受","Body")}
        if k=="expense"{return s.tr("支出","Expenses")}
        if k=="balances"{return s.tr("垫付","Shared")}
        return Desk.named(k).title(s.en)
    }
    func move(_ i:Int){month=Calendar.current.date(byAdding:.month,value:i,to:month) ?? month}
}

