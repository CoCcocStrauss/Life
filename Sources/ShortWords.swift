import SwiftUI

struct ShortWord:Equatable{
    var id:String
    var text:String
    var amount=""
    var tool:UUID?
}
extension Store{
    static let lexicon:[String:[String]]=[
        "expense":["钱","记账","pay","spent"],"journal":["记","日记","journal"],"task":["待办","todo"],
        "symptom":["感受","body"],"medicine":["用药","med"],"activity":["运动","move"],"mood":["心情","mood"],
        "reading":["书","book"],"film":["电影","film"],"music":["音乐","music"],"buy":["想买","wish"],
        "decision":["决定","decide"],"sleep":["睡眠","sleep"],"therapy":["咨询","therapy"],"doctor":["就医","visit"],
        "loan":["借款","loan"],"closet":["衣柜","closet"],"go":["想去","place"],"letter":["信","letter"]]
    var commandNames:[String]{Self.lexicon.values.flatMap{$0}}
    func splitDinner(_ raw:String)->Item?{
        let cn=raw.match(#"^([^0-9，,。?？\n]{1,26}?)\s*[¥￥]?(\d{1,10}(?:\.\d{1,2})?)\s*元?[,， ]+\s*我[和跟]([^，,。?？\n]{1,14}?)\s*(?:平分|各一半|AA)[,， ]+\s*我(?:先付|付的|垫付|垫的)了?[。！!]?$"#)
        let eng=raw.match(#"^([^0-9,\n?]{1,26}?)\s+[¥￥]?(\d{1,10}(?:\.\d{1,2})?)\s*,\s*split with ([^,\n?]{1,30}?),\s*I paid[.!]?$"#)
        guard let p=cn ?? eng,let paid=validPrice(p[2]),paid>1,!p[1].clean.isEmpty,!p[3].clean.isEmpty else{return nil}
        return Item(kind:.expense,text:p[1].clean,date:now,mine:true,person:canon(p[3].clean),cents:(paid+1)/2,file:Detail(desk:"expense"),restricted:true,paid:paid,settled:false)
    }
    func shortWord(_ raw:String)->ShortWord?{
        let s=raw.clean
        if s.isEmpty || s.contains("\n"){return nil}
        if let parts=s.match(#"^(?:钱|记账|pay\s+|spent\s+)\s*[¥￥]?(\d{1,10}(?:[.,]\d{1,2})?)\s*元?\s*([^\d.,].*)?$"#),validPrice(parts[1]) != nil{
            return ShortWord(id:"expense",text:parts[2].clean,amount:parts[1])
        }
        for tool in activeTools{
            for alias in [tool.name,tool.alias] where !alias.isEmpty && s.folded.hasPrefix(alias.folded+" "){
                return ShortWord(id:tool.name,text:String(s.dropFirst(alias.count)).clean,tool:tool.id)
            }
        }
        guard let i=s.firstIndex(where:\.isWhitespace) else{return nil}
        let first=String(s[..<i]).folded
        guard let pair=Self.lexicon.first(where:{$0.value.contains(first)}) else{return nil}
        if pair.key=="expense"{return nil}
        return ShortWord(id:pair.key,text:String(s[i...]).clean)
    }
    func wordName(_ draft:ShortWord)->String{
        if draft.tool != nil{return draft.id}
        if draft.id=="task"{return Kind.task.title(en)}
        return Desk.named(draft.id).title(en)
    }
    func reviewWord(_ d:ShortWord){
        quickSource=composer;seedPrice=d.amount
        if let tool=d.tool {panel = .screen(.customEntry(tool,nil,d.text))}
        else if d.id=="task"{
            let moment=Moment(d.text,now:now)
            composeSeed=moment.rest.clean.isEmpty ? d.text:moment.rest.clean
            seedTime=moment.clock ?? ""
            panel = .plan(nil,nil,moment.date,nil)
        }else{panel = .entry(d.id,nil,d.text)}
    }
}
struct WordPreview:View{
    @EnvironmentObject var s:Store
    var body:some View{
        if let d=s.shortWord(s.composer),!s.skipSyntax,s.editKind == .chat{
            HStack{
                Button{s.reviewWord(d)}label:{
                    Glyph("arrow.turn.down.right",13);Text(s.wordName(d)).fontWeight(.medium)
                    if !d.amount.isEmpty{Text("¥"+d.amount)}
                    Text(d.text).lineLimit(1);Spacer();Glyph("chevron.right",11)
                }
                IconKey("xmark",s.tr("仅聊天","Just chat"),12){s.skipSyntax=true}
            }.padding(.horizontal,18).font(.system(size:12))
        }
    }
}
struct WordStrip:View{
    @EnvironmentObject var s:Store
    @Binding var choose:Bool
    var body:some View{
        ScrollView(.horizontal,showsIndicators:false){
            HStack(spacing:6){
                ForEach(["expense","symptom","activity","mood","medicine","task","journal","reading","film","music"],id:\.self){id in
                    Button(s.wordName(ShortWord(id:id,text:""))){
                        s.editKind = .chat
                        let e=Store.lexicon[id]!
                        s.composer=(s.en ? e.last!:e.first!)+" "+s.composer
                        s.skipSyntax=false;choose=false
                    }.padding(.horizontal,11).frame(height:31).background(Color.fog,in:Capsule())
                }
                ForEach(s.activeTools){t in Button(t.name){
                    s.editKind = .chat;s.composer=t.name+" "+s.composer;s.skipSyntax=false;choose=false
                }.padding(.horizontal,11).frame(height:31).background(Color.fog,in:Capsule())}
            }.font(.system(size:12)).padding(.horizontal,14)
        }.frame(height:36)
    }
}

