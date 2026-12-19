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
struct MePage: View {
    @EnvironmentObject var s:Store
    var body: some View {
        ScrollView {
            VStack(spacing:0) {
                Button{ s.panel = .profile } label:{
                    VStack(spacing:11) {
                        Pet().scaleEffect(1.65).frame(width:72,height:72).background(Color.fog,in:Circle())
                        Text(s.book.name.isEmpty ? s.tr("我","Me") : s.book.name)
                            .font(.system(size:18,weight:.semibold))
                        if !s.book.chapter.isEmpty {Text(s.book.chapter).font(.system(size:13))}
                    }.padding(.vertical,30).frame(maxWidth:.infinity)
                }
                if !s.book.about.isEmpty {
                    Text(s.book.about).lineSpacing(4).padding(.bottom,20).frame(maxWidth:.infinity,alignment:.leading)
                }
                let options = [("flag",s.tr("生活主线","Life tracks"),Panel.tracks),("bell",s.tr("规则","Rules"),.rules),("person.text.rectangle",s.tr("说明书","About me"),Panel.profile),("photo",s.tr("封面","Cover"),.cover),("gearshape",s.tr("偏好","Preferences"),.settings)]
                ForEach(options.indices,id:\.self){ i in
                    Divider()
                    Button {s.panel = options[i].2} label:{
                        HStack(spacing:13) {
                            Glyph(options[i].0,17).frame(width:23)
                            Text(options[i].1)
                            Spacer()
                            Glyph("chevron.right",12).foregroundStyle(Color.sub)
                        }.frame(height:52)
                    }
                }
            }.padding(.horizontal,22)
        }
    }
}
