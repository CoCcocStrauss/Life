import SwiftUI
extension Store {
    func stamp(_ d:Date)->String {
        let age=Int(max(now,Date()).timeIntervalSince(d)/60)
        if age<1 {return tr("刚刚","now")}
        if age<60 {return "\(age)"+tr(" 分钟","m")}
        if age<1440 {return "\(age/60)"+tr(" 小时","h")}
        return shortDate(d,en)
    }
    func handle(_ id:String)->String {
        if let track=track(UUID(uuidString:id)) {
            if let alt=track.alt {return "@"+alt.lowercased()}
            return "@"+track.icon.split(separator:".")[0].lowercased()+"_"+id.prefix(4).lowercased()
        }
        if UUID(uuidString:id) != nil {return "@local_"+id.prefix(5).lowercased()}
        return "@"+id
    }
    func visibleReplies(to id:UUID) -> [Item] {
        book.entries.filter { $0.replyTo == id && visible($0) && !$0.hidden && active($0.track) && !voice(resolved($0).actor).muted }
    }
    func replyTo(_ parent:UUID,_ text:String){
        guard let origin=item(parent),!text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{return}
        var m=Item(kind:.memory,text:text,mine:true,replyTo:origin.id)
        m.publisher="me";add(m)
    }
}
struct Wall:View {
    @EnvironmentObject var s:Store
    let key:String
    var body:some View {
        let voice=s.voice(key)
        let posts=s.stream(2).filter{$0.actor==key}
        VStack(spacing:0) {
            HStack(spacing:10) {
                Byline(id:key)
                VStack(alignment:.leading,spacing:4) {
                    Text(s.handle(key)).font(.system(size:13,weight:.medium))
                    Text(String(posts.count)+s.tr(" 条动态",posts.count == 1 ? " post":" posts")).font(.system(size:12)).foregroundStyle(Color.sub)
                }
                Spacer()
                if key != "me" {
                    IconKey(voice.muted ? "speaker.slash.fill":"speaker.wave.2",s.tr("静音","Mute"),15){
                        var v=voice;v.muted.toggle();s.saveVoice(key,v)
                    }
                    Button {
                        var v=voice;v.followed.toggle();s.saveVoice(key,v)
                    } label:{
                        Text(voice.followed ? s.tr("已关注","Following"):s.tr("关注","Follow"))
                            .font(.system(size:12,weight:.medium)).padding(.horizontal,13).frame(height:31)
                            .foregroundStyle(voice.followed ? Color.ink:Color.white).background(voice.followed ? Color.fog:Color.ink,in:Capsule())
                    }
                }
            }.padding(.bottom,15)
            Divider()
            ScrollView {
                LazyVStack(spacing:0) {
                    if posts.isEmpty {EmptyMark()}
                    ForEach(posts){m in FeedRow(item:m,conversation:false);Divider()}
                }
            }.padding(.horizontal,-17).frame(maxHeight:.infinity)
        }
    }
}
struct ThreadView:View {
    @EnvironmentObject var s:Store
    let original:Item
    var body:some View {
        ScrollView {
            LazyVStack(spacing:0){
                if let parent=s.item(original.replyTo),s.visible(parent) {
                    FeedRow(item:s.resolved(parent),conversation:false)
                    Divider()
                }
                FeedRow(item:original,conversation:original.kind == .chat && !original.hidden && !s.voice(original.actor).muted,inThread:true)
                Divider()
                ForEach(s.visibleReplies(to:original.id)){ m in
                    FeedRow(item:s.resolved(m),conversation:false)
                    Divider()
                }
            }
        }.padding(.horizontal,-17).frame(maxHeight:.infinity)
        HStack {
            Button {s.push(.replyTo(original.id))} label:{
                HStack{Glyph("bubble.left",15);Text(s.tr("回复","Reply"));Spacer()}
                    .font(.system(size:13)).padding(.horizontal,15).frame(height:36)
                    .background(Color.fog,in:Capsule())
            }
            if original.special==nil && original.kind != .boundary {
                IconKey("pencil",s.tr("原记录","Original")){s.push(.task(original.id))}
            }
        }.padding(.top,8)
    }
}
struct ReplyBox:View {
    @EnvironmentObject var s:Store
    let parent:UUID
    @State private var draft=""
    var body:some View {
        if let m=s.item(parent) {
            VStack(alignment:.leading,spacing:12){
                Text(s.author(s.resolved(m).actor)).fontWeight(.medium)
                Text(m.display(s.en)).foregroundStyle(Color.sub).lineLimit(3)
                TextField("",text:$draft,axis:.vertical).lineLimit(2...7).lifeField().accessibilityLabel(s.tr("回复","Reply"))
                HStack {
                    Text(s.handle("me")).foregroundStyle(Color.sub);Spacer()
                    IconKey("arrow.up.circle.fill",s.tr("发送","Send"),24){
                        s.replyTo(parent,draft)
                        if s.history.last == .post(parent){s.back()}
                        else {s.panel = .post(parent)}
                    }.disabled(draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
