import SwiftUI
extension Store {
    func generateConversation(_ raw:String,_ d:Dialogue) {
        guard book.modelOff != true,OnDevice.available else{offline(raw,d);return}
        let history=book.entries.dropLast().filter{m in
            guard !m.confidential,m.kind == .chat,m.link==nil,!m.hidden,Date().timeIntervalSince(m.date)<86400,
                  WebClip.parse(m.text)==nil else{return false}
            if let ref=item(m.reference),ref.confidential{return false}
            return m.reference==nil || m.id==d.lastReply
        }.suffix(6)
        let instruction=en ?
        "You are Master, a warm, understated personal companion. Answer the last message in English. Speak naturally, 1-3 short sentences. Listen first. No headings or boilerplate. You have no ability to perform actions, save, set reminders or see live facts. Never claim you did. Use no invented personal details." :
        "你是Master，和熟人聊微信。对方分享一件事就接最具体的细节，开玩笑就一起笑，倾诉时别急着解决问题。自然口语，一两句就够，别用客服腔或习惯性反问。对方问正事就直接答。别猜别人心思，别编故事或声称有身体、联网、已操作手机。只用中文。"
        func safe(_ s:String)->String {s.replacingOccurrences(of:"<|",with:"‹|").replacingOccurrences(of:"|>",with:"|›")}
        var guide=instruction
        if d.listening {guide+=tr("现在只倾听，不提建议。"," Just listen. No advice.")}
        if !book.name.isEmpty {guide+=tr("对方的昵称是"," Their name is ")+safe(book.name.brief(18))}
        if !book.about.isEmpty {guide+="\n"+safe(book.about.brief(80))}
        var prompt="<|im_start|>system\n"+guide+"<|im_end|>\n"
        for msg in history {
            prompt+="<|im_start|>"+(msg.mine ? "user":"assistant")+"\n"+safe(msg.display(en).brief(70))+"<|im_end|>\n"
        }
        prompt+="<|im_start|>user\n"+safe(raw.brief(420))+"<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n"
        waitingFor=d.lastMessage;thread=d
        generation=Task {
            defer {if !Task.isCancelled {self.generation=nil}}
            do {
                let key=d.lastMessage
                let response=try await OnDevice.main.generate(prompt){ [weak self] part in
                    Task { @MainActor [weak self] in
                        let visible=ChatVoice.readable(part)
                        guard let self,self.waitingFor==key,visible.count>self.fragment.count else{return}
                        self.fragment=visible
                    }
                }
                guard !Task.isCancelled,waitingFor==d.lastMessage else{return}
                waitingFor=nil
                let reply=ChatVoice.readable(response)
                if reply.isEmpty {respond("我刚才会错意了。你接着说。","I lost the thread for a second. Go on.",d)}
                else {respond(reply,reply,d)}
            } catch {
                guard !Task.isCancelled,waitingFor==d.lastMessage else{return}
                waitingFor=nil;offline(raw,d,failed:true)
            }
        }
    }
    func offline(_ raw:String,_ d:Dialogue,failed:Bool=false) {
        if failed {respond("本地模型这次没接上。日程和记录还可以照常查。","The local model didn’t respond. Your planner and records still work.",d);return}
        let q=raw.speech
        if q.hasAny(["压力","迷茫","焦虑","难过","烦","sad","stressed"]) {
            respond("听起来今天不太好过。最让你挂心的是什么？","That sounds heavy. What’s weighing on you most?",d)
        } else if q.hasAny(["开心","高兴","好耶","太棒","happy","great"]) {
            respond("好呀。最想记住的是哪一刻？","What part of that do you want to remember?",d)
        } else if d.listening {
            respond("嗯，我在。","I’m here.",d)
        } else {
            respond("这句我没听明白。你想留个记录，还是在找之前的事？","I missed that. Are you saving something or looking for a past entry?",d,buttons:["diary","task"])
        }
    }
}
struct LocalOptions:View {
    @EnvironmentObject var s:Store
    var body:some View {
        VStack(spacing:10){
            Toggle("Qwen3 1.7B",isOn:Binding(get:{OnDevice.available && s.book.modelOff != true},set:{v in
                s.book.modelOff = !v
                if !v,s.generation != nil {s.generation?.cancel();s.generation=nil;s.waitingFor=nil;s.fragment=""}
                s.manageModel(v)
            })).toggleStyle(.switch).disabled(!OnDevice.available)
            Divider()
            HStack {
                Text(s.tr("主动找我","Check in"))
                Spacer()
                Picker("",selection:Binding(get:{s.book.frequency ?? 2},set:{s.book.frequency=$0})){
                    ForEach(0..<3,id:\.self){i in Text((s.en ? ["Off","Occasionally","Often"]:["关闭","偶尔","经常"])[i]).tag(i)}
                }.labelsHidden().frame(width:165)
            }
            if !(s.book.avoid ?? []).isEmpty || (s.book.snoozeUntil ?? .distantPast)>s.now {
                Button(s.tr("恢复搁置的话题","Resume paused topics")){s.book.avoid=[];s.book.snoozeUntil=nil}
            }
            Divider()
            Button {s.push(.city)} label:{
                HStack{Glyph("cloud.sun",17);Text(s.tr("天气城市","Weather city"));Spacer();Text(s.book.city?.name ?? "");Glyph("chevron.right",12)}.frame(height:37)
            }
            Toggle(s.tr("怕冷","I run cold"),isOn:Binding(get:{s.book.cold==true},set:{s.book.cold=$0})).toggleStyle(.switch)
        }.padding(.vertical,12)
    }
}
struct CityEditor:View {
    @EnvironmentObject var s:Store
    @State private var value=""
    @State private var busy=false
    var body:some View {
        HStack{
            TextField(s.tr("城市","City"),text:$value).lifeField()
            if busy {ProgressView().controlSize(.small)}
            else {IconKey("checkmark",s.tr("保存","Save")){
                busy=true
                Task {
                    defer {busy=false}
                    do {
                        let city:City
                        if let known=City.inText(value){city=known}
                        else {city=try await Weather.locate(value.clean,en:s.en)}
                        s.book.city=city;s.book.forecast=nil;s.cityDraft="";s.back()
                    }catch {s.error=s.tr("暂时没查到这个城市","Could not find that city")}
                }
            }.disabled(value.clean.count<2 || value.count>50)}
        }.onAppear{value=s.cityDraft.isEmpty ? (s.book.city?.name ?? ""):s.cityDraft;s.cityDraft=""}
    }
}
struct TypingDots:View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body:some View {
        TimelineView(.animation(minimumInterval:0.06,paused:reduce)){t in
            HStack(spacing:4){
                ForEach(0..<3,id:\.self){i in
                    let a=sin(t.date.timeIntervalSinceReferenceDate*7-Double(i)*1.3)
                    Circle().fill(Color.sub).frame(width:5,height:5).offset(y:reduce ? 0:-2*a)
                }
            }.padding(.horizontal,14).frame(height:31).background(Color.fog,in:Capsule())
        }.frame(maxWidth:.infinity,alignment:.leading).accessibilityLabel("Master…")
    }
}
struct Suggestions:View {
    @EnvironmentObject var s:Store
    let options:[String]
    var body:some View {
        ScrollView(.horizontal,showsIndicators:false){
            HStack(spacing:6){
                ForEach(options,id:\.self){action in
                    Button {s.send(action)}label:{
                        Text(s.line(action)).font(.system(size:12,weight:.medium)).padding(.horizontal,13).frame(height:30)
                            .background(Color.white,in:Capsule()).overlay(Capsule().strokeBorder(Color.rule,lineWidth:0.9))
                    }
                }
            }
        }.frame(height:32)
    }
}
