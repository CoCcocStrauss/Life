import SwiftUI

struct KnowledgeHome:View {
    @EnvironmentObject var s:Store
    @State private var topic=""
    @State private var key=""
    @State private var showAdd=false
    @State private var showSettings=false
    @State private var showVocabulary=false
    @State private var showBlocked=false
    @State private var expanded:String?
    @State private var subscribing=false
    @State private var automatic=false
    @State private var sharing=false
    @State private var removing=false
    @State private var keySaved=false
    @State private var keyError=false
    @State private var results=[KnowledgeInterest]()
    @State private var facts=[(String,String,String)]()
    private var k:KnowledgeBase{s.knowledge}
    func reload() {results=s.knowledgeInterests();facts=s.knowledgeFacts()}
    private func toggleTitle(_ cn:String,_ en:String,_ show:Binding<Bool>)->some View {
        Button{show.wrappedValue.toggle()}label:{
            HStack{
                Text(s.tr(cn,en)).fontWeight(.medium)
                Spacer()
                Glyph(show.wrappedValue ? "chevron.up":"chevron.down",11)
            }.contentShape(Rectangle()).frame(minHeight:36)
        }
    }
    private var settings:some View {
        VStack(alignment:.leading,spacing:15){
            HStack{
                Text(s.tr("来源","Source"))
                Spacer()
                Menu{
                    ForEach(SearchChannel.allCases,id:\.rawValue){mode in
                        Button(mode.label(s.en)){if k.mode != mode {s.setKnowledgeMode(mode);key=""}}
                    }
                }label:{Text(k.mode.label(s.en))}.fixedSize()
            }
            if k.mode != .off {
                if k.mode == .web {
                    SecureField("Tavily API Key",text:$key).textFieldStyle(.plain)
                    HStack{
                        Button(s.tr("保存密钥","Save key")){
                            let value=key.clean
                            guard value.hasPrefix("tvly-"),value.count<256,value.allSatisfy({$0.isASCII && ($0.isLetter || $0.isNumber || $0=="-" || $0=="_")}) else{keyError=true;return}
                            do {
                                try MasterKey.commit(value,space:s.personal,service:.tavily)
                                key="";keySaved=true;keyError=false
                            }catch{keyError=true}
                        }.disabled(key.clean.isEmpty)
                        Spacer()
                        Button(s.tr("移除密钥","Remove key")){
                            do{try MasterKey.commit(nil,space:s.personal,service:.tavily)
                                key="";keySaved=false;keyError=false;s.setKnowledgeMode(.off)
                            }catch{keyError=true}
                        }
                    }
                    if keySaved || keyError {Text(keyError ? s.tr("请检查密钥","Check key"):s.tr("已保存在钥匙串","Saved in Keychain")).foregroundStyle(Color.sub)}
                }
                Toggle(s.tr("自动更新","Auto-refresh"),isOn:Binding(get:{k.automatic},set:{on in
                    if on {automatic=true}
                    else{s.stopKnowledge();s.knowledge.automatic=false}
                })).toggleStyle(.switch)
                Toggle(s.tr("供 DeepSeek 参考","Use in DeepSeek replies"),isOn:Binding(get:{k.share},set:{on in
                    if on {sharing=true}
                    else{s.knowledge.share=false;s.cloudContext=MasterContext()}
                })).toggleStyle(.switch)
                Text(s.tr("只发送主题词。\(k.mode == .web ? "Tavily 搜索可能计费。":"")","Only topic terms are searched. \(k.mode == .web ? "Tavily charges may apply.":"")"))
                    .font(.system(size:12)).foregroundStyle(Color.sub)
                toggleTitle("自动识别的公开主题","Public topics", $showVocabulary)
                if showVocabulary {
                    ForEach(PublicTopic.catalog){t in
                        HStack{
                            Text(s.term(t,k.mode))
                            Spacer()
                            Button{
                                if k.blocked.contains(t.id) {s.knowledge.blocked.removeAll{$0==t.id}}
                                else {s.forgetKnowledge(t)}
                                reload()
                            }label:{Glyph(k.blocked.contains(t.id) ? "minus.circle":"checkmark.circle.fill",16)}
                            .accessibilityLabel(s.tr("切换主题","Toggle topic"))
                        }
                    }
                }
            }
            if !k.blocked.isEmpty {
                toggleTitle("不再关注","Ignored",$showBlocked)
                if showBlocked {
                    ForEach(k.blocked,id:\.self){id in
                        HStack{
                            Text(PublicTopic.catalog.first{$0.id==id}?.label(s.en) ?? String(id.dropFirst("custom-".count)));Spacer()
                            Button(s.tr("恢复","Restore")){s.knowledge.blocked.removeAll{$0==id};reload()}
                        }
                    }
                }
            }
            if !k.pages.isEmpty {
                Button(s.tr("清空联网资料","Clear downloaded references")){removing=true}
            }
        }.font(.system(size:13)).padding(.bottom,14)
    }
    private func group(_ g:KnowledgeInterest)->some View {
        let page=k.pages.first{$0.id==g.id}
        return VStack(alignment:.leading,spacing:13){
            Button{expanded=expanded==g.id ? nil:g.id}label:{
                HStack(spacing:10){
                    Glyph(g.pinned ? "pin":"bookmark",14).frame(width:18)
                    Text(g.topic.label(s.en)).font(.system(size:15,weight:.medium)).lineLimit(1)
                    Spacer()
                    if g.localOnly {Glyph("lock",11).accessibilityLabel(s.tr("仅在本机","On device"))}
                    if !g.items.isEmpty {Text(String(g.items.count)).monospacedDigit().foregroundStyle(Color.sub)}
                    if let page {Text(shortDate(page.date,s.en)).font(.system(size:12)).foregroundStyle(Color.sub)}
                    Glyph(expanded==g.id ? "chevron.up":"chevron.down",11)
                }.frame(minHeight:39).contentShape(Rectangle())
            }
            if expanded==g.id {
                VStack(alignment:.leading,spacing:14){
                    ForEach(Array(g.items.prefix(4))){row in
                        Button{s.push(.task(row.id))}label:{
                            HStack{
                                Glyph(row.kind.icon,13)
                                Text(row.display(s.en)).lineLimit(1)
                                Spacer();Glyph("arrow.up.right",11)
                            }
                        }
                    }
                    if let page {
                        HStack{
                            Text(page.channel.label(s.en))
                            Spacer()
                            Text(page.term).lineLimit(1)
                            if page.previousDate != nil {Text("+\(page.newSources ?? 0)")}
                        }.font(.system(size:12)).foregroundStyle(Color.sub)
                        ForEach(page.sources){source in
                            Link(destination:source.url){
                                VStack(alignment:.leading,spacing:5){
                                    Text(verbatim:source.title).lineLimit(3).fontWeight(.medium)
                                    if !source.excerpt.isEmpty {Text(verbatim:source.excerpt).lineLimit(3).foregroundStyle(Color.sub)}
                                    Text((source.publication?.isEmpty==false ? source.publication!:(source.url.host ?? ""))+" ↗").font(.system(size:11.5)).foregroundStyle(Color.sub)
                                }.multilineTextAlignment(.leading)
                            }
                        }
                    }
                    HStack(spacing:12){
                        if g.localOnly {
                            if s.publicTermAllowed(g.topic.cn) && k.subscriptions.count<20 {
                                Button(s.tr("订阅公开主题","Follow publicly")){topic=g.topic.cn;subscribing=true}
                            }else {Text(s.tr("仅在本机","On device"))}
                        }else if k.mode != .off {
                            Button{s.refreshKnowledge(g.topic)}label:{
                                HStack(spacing:6){Glyph("arrow.clockwise",13);Text(s.term(g.topic,k.mode)).lineLimit(1)}
                            }.disabled(s.knowledgeBusy)
                        }
                        Spacer()
                        Button(s.tr("不再关注","Forget")){
                            s.forgetKnowledge(g.topic);expanded=nil;reload()
                        }.foregroundStyle(Color.sub)
                    }.frame(minHeight:31)
                }.padding(.leading,27).font(.system(size:13)).padding(.bottom,12)
            }
        }
    }
    var body:some View{
        ScrollView{
            VStack(alignment:.leading,spacing:10){
                HStack{
                    Text(s.tr("近期关注","Recent interests")).font(.system(size:16,weight:.semibold))
                    Spacer()
                    if s.knowledgeBusy {ProgressView().controlSize(.small)}
                    IconKey("plus",s.tr("添加主题","Add topic"),15){showAdd.toggle()}
                }
                if showAdd {
                    HStack {
                        TextField(s.tr("公开主题词","Public topic"),text:$topic).textFieldStyle(.plain)
                        Button{ subscribing=true }label:{Glyph("checkmark.circle.fill",22)}
                            .disabled(!s.publicTermAllowed(topic) || k.subscriptions.count>=20)
                    }.padding(.vertical,10)
                }
                if results.isEmpty {Text(s.tr("最近 90 天，至少两条相关收藏或心愿。","Topics appear after two related saves in 90 days.")).font(.system(size:12)).foregroundStyle(Color.sub)}
                ForEach(results){g in group(g)}
                if !s.knowledgeMessage.isEmpty {Text(s.knowledgeMessage).foregroundStyle(Color.sub)}
                if !facts.isEmpty {
                    Text(s.tr("仅在本机","On this device")).font(.system(size:16,weight:.semibold)).padding(.top,21)
                    ForEach(facts.indices,id:\.self){i in
                        HStack(spacing:10){
                            Glyph(facts[i].0,14).frame(width:18)
                            VStack(alignment:.leading,spacing:5){
                                Text(facts[i].1).font(.system(size:12)).foregroundStyle(Color.sub)
                                Text(facts[i].2)
                            }
                        }.padding(.vertical,7)
                    }
                }
                toggleTitle("联网搜索","Online search",$showSettings).padding(.top,20)
                if showSettings {settings}
                else {Text(k.mode.label(s.en)).font(.system(size:12)).foregroundStyle(Color.sub)}
            }.padding(.vertical,15).padding(.bottom,35)
        }.font(.system(size:14)).buttonStyle(.plain).onAppear{reload()}
        .onChange(of:s.knowledgeBusy){_,busy in if !busy{reload()}}
        .alert(s.tr("订阅公开主题？","Follow this public topic?"),isPresented:$subscribing){
            Button(s.tr("取消","Cancel"),role:.cancel){}
            Button(s.tr("订阅","Follow")){
                let t=PublicTopic.named(topic.clean)
                guard s.publicTermAllowed(topic) else{return}
                var copy=k
                copy.blocked.removeAll{$0==t.id}
                if !copy.subscriptions.contains(where:{PublicTopic.named($0).id==t.id}){copy.subscriptions.append(topic.clean)}
                s.knowledge=copy;expanded=t.id;topic="";showAdd=false;reload()
            }
        }message:{Text(s.tr("开启联网更新后，搜索服务会收到这个主题。不要填写私人信息。","When updating online the provider will receive this term. Avoid private details.")+"\n"+topic.clean)}
        .alert(s.tr("自动更新？","Enable auto-refresh?"),isPresented:$automatic){
            Button(s.tr("取消","Cancel"),role:.cancel){}
            Button(s.tr("开启","Enable")){s.knowledge.automatic=true}
        }message:{Text(s.tr("打开 Life 时，每 24 小时最多向 \(k.mode.label(false)) 发送一个公开主题。包括订阅和自动识别的主题。","While Life is active, at most one public topic every 24 hours goes to \(k.mode.label(true)), from subscriptions or detected topics.")+"\n"+results.filter{!$0.localOnly}.prefix(3).map{s.term($0.topic,k.mode)}.joined(separator:", "))}
        .alert(s.tr("允许引用公开资料？","Use public references?"),isPresented:$sharing){
            Button(s.tr("取消","Cancel"),role:.cancel){}
            Button(s.tr("允许","Allow")){s.knowledge.share=true}
        }message:{Text(s.tr("启用 DeepSeek 后，相关问答可附带公开来源的标题和摘要。","When DeepSeek is enabled, related conversations may include public titles and excerpts."))}
        .alert(s.tr("清空联网资料？","Clear references?"),isPresented:$removing){
            Button(s.tr("取消","Cancel"),role:.cancel){}
            Button(s.tr("清空","Clear"),role:.destructive){s.stopKnowledge();s.knowledge.pages=[];s.knowledge.automatic=false;s.cloudContext=MasterContext()}
        }
    }
}
