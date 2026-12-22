import SwiftUI
struct SearchLine: View {
    @Binding var find: String
    var body: some View {
        HStack(spacing:9) {
            Glyph("magnifyingglass",14).foregroundStyle(Color.sub)
            TextField("",text:$find).textFieldStyle(.plain).accessibilityLabel("Search")
            if !find.isEmpty {
                Button{find=""}label:{Glyph("xmark.circle.fill",14)}
            }
        }.padding(.horizontal,13).frame(height:35).background(Color.fog,in:RoundedRectangle(cornerRadius:11))
    }
}
struct EntryRow: View {
    @EnvironmentObject var s: Store
    var item: Item
    var body: some View {
        Button {s.push(.task(item.id))} label:{
            HStack(spacing:12) {
                Glyph(item.kind.icon,16).frame(width:21)
                Text(item.display(s.en)).strikethrough(item.done).lineLimit(2).multilineTextAlignment(.leading)
                Spacer()
                if !item.person.isEmpty { Text(item.person).lineLimit(1).font(.caption).foregroundStyle(Color.sub) }
                if !item.time.isEmpty {Text(item.time).font(.caption).foregroundStyle(Color.sub)}
                if item.byMail {Glyph("envelope",12).foregroundStyle(Color.sub)}
            }.frame(minHeight:60)
        }
    }
}
struct EmptyMark: View {
    var body: some View {
        Glyph("tray",25).foregroundStyle(Color.sub).frame(maxWidth:.infinity,minHeight:90)
    }
}
struct GuideNotes:Codable,Equatable {
    var style=""
    var support=""
    var boundaries=""
    var useInChat=true
}
extension Book {
    func guideText(en:Bool)->String {
        let hints=manual ?? GuideNotes()
        guard hints.useInChat else{return ""}
        let parts=[about,hints.style,hints.support,hints.boundaries]
        let labels=en ? ["About me","How to talk to me","When I’m drained","My boundaries"]:["关于我","和我说话时","没电时","我的边界"]
        return parts.indices.compactMap{i in
            let value=parts[i].clean
            return value.isEmpty ? nil:labels[i]+"  "+value.brief(85)
        }.joined(separator:"\n")
    }
}
struct MePage:View {
    @EnvironmentObject var s:Store
    var body:some View {
        ScrollView{
            VStack(alignment:.leading,spacing:0){
                Button{s.push(.screen(.identity))}label:{
                    HStack(spacing:17){
                        Pet().scaleEffect(1.7).frame(width:68,height:68).background(Color.fog,in:Circle())
                        VStack(alignment:.leading,spacing:6){
                            if !s.book.name.isEmpty {Text(s.book.name).font(.system(size:21,weight:.semibold)).lineLimit(1)}
                            if !s.book.chapter.isEmpty {Text(s.book.chapter).font(.system(size:13.5)).foregroundStyle(Color.sub).lineLimit(2).multilineTextAlignment(.leading)}
                        }
                        Spacer()
                        Glyph("pencil",16)
                    }.contentShape(Rectangle())
                }.accessibilityLabel(s.tr("编辑个人资料","Edit profile")).padding(.top,34).padding(.bottom,36)
                Line5(icon:"flag",text:s.tr("生活主线","Life tracks"),value:s.live.isEmpty ? "":String(s.live.count)){s.panel = .tracks}
                Line5(icon:"bell",text:s.tr("规则","Rules")){s.panel = .rules}
                Color.clear.frame(height:20)
                Line5(icon:"text.book.closed",text:s.tr("说明书","About me")){s.panel = .profile}
                Line5(icon:"books.vertical",text:s.tr("知识库","Knowledge")){s.panel = .knowledge}
                Line5(icon:"photo",text:s.tr("封面","Cover")){s.panel = .cover}
                Color.clear.frame(height:20)
                Line5(icon:"slider.horizontal.3",text:s.tr("偏好","Preferences")){s.panel = .settings}
                Color.clear.frame(height:24)
                Line5(icon:"trash",text:s.tr("清空所有数据","Erase all data")){s.panel = .erase}
            }.padding(.horizontal,24)
        }
    }
}
struct IdentityEditor:View {
    @EnvironmentObject var s:Store
    @State private var name:String
    @State private var chapter:String
    init(book:Book){
        _name=State(initialValue:book.name)
        _chapter=State(initialValue:book.chapter)
    }
    var body:some View{
        VStack(alignment:.leading){
            Pet().scaleEffect(1.7).frame(width:68,height:68).background(Color.fog,in:Circle()).padding(.vertical,24)
            PaperField(s.tr("昵称","Name"),$name)
            PaperField(s.tr("当前章节","Chapter"),$chapter,3)
            Spacer()
            HStack{Spacer();PaperCheck(ready:true){
                var b=s.book
                b.name=name.clean;b.chapter=chapter.clean;s.book=b;s.back()
            }}
        }
    }
}
struct PersonalGuide:View {
    @EnvironmentObject var s:Store
    @State private var about:String
    @State private var draft:GuideNotes
    init(book:Book) {
        _about=State(initialValue:book.about)
        _draft=State(initialValue:book.manual ?? GuideNotes())
    }
    var body:some View {
        VStack(spacing:4){
            ScrollView{
                VStack(alignment:.leading,spacing:23) {
                    entry("book.closed",s.tr("关于我","In my own words"),$about)
                    entry("bubble.left",s.tr("和我说话的方式","How to talk to me"),$draft.style)
                    entry("battery.25",s.tr("没电时怎么帮我","When I’m drained"),$draft.support)
                    entry("hand.raised",s.tr("我的边界","My boundaries"),$draft.boundaries)
                    Toggle(s.tr("让 Master 在聊天时参考","Use in Master chats"),isOn:$draft.useInChat)
                        .toggleStyle(.switch).font(.system(size:13.5))
                }.padding(.vertical,18)
            }.scrollDismissesKeyboard(.interactively)
            HStack{
                Spacer()
                PaperCheck(ready:true){
                    var b=s.book
                    b.about=about.clean;b.manual=draft;s.book=b;s.back()
                }
            }
        }
    }
    func entry(_ icon:String,_ title:String,_ value:Binding<String>)->some View {
        VStack(alignment:.leading,spacing:9){
            HStack(spacing:8){Glyph(icon,14);Text(title).font(.system(size:14,weight:.semibold))}
            TextField("",text:value,prompt:Text("—").foregroundColor(.sub),axis:.vertical)
                .font(.system(size:14)).lineSpacing(5).textFieldStyle(.plain)
                .lineLimit(2...12).accessibilityLabel(title)
        }
    }
}
