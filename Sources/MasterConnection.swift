import SwiftUI

struct MasterConnection:View {
    @EnvironmentObject var s:Store
    @Environment(\.dismiss) private var dismiss
    @State private var value=""
    @State private var status=""
    @State private var busy=false
    @State private var operation:Task<Void,Never>?
    @State private var confirmRemoval=false
    @State private var verified=false
    var body:some View {
        VStack(alignment:.leading,spacing:17) {
            HStack {
                Text("DeepSeek").font(.headline)
                Spacer()
                Button(s.tr("完成","Done")){dismiss()}.keyboardShortcut(.cancelAction)
            }
            Text(s.personal ? s.tr("个人空间","Personal space"):s.tr("示例空间","Sample space"))
                .font(.subheadline)
            Picker(s.tr("对话模型","Chat model"),selection:Binding(get:{s.studio.useProChat==true},set:{flag in
                s.studio.useProChat=flag;s.cloudContext=MasterContext()
            })){
                Text("Flash").tag(false)
                Text("Pro").tag(true)
            }.pickerStyle(.segmented).disabled(busy)
            SecureField(s.tr("输入 API Key","Enter API key"),text:$value)
                .textFieldStyle(.roundedBorder).disabled(busy)
                .onChange(of:value){_,v in if !v.isEmpty {verified=false;status=""}}
            HStack {
                Button(value.clean.isEmpty ? s.tr("测试已存密钥","Test saved key"):s.tr("测试并启用","Test and enable")) {connect()}
                    .buttonStyle(.borderedProminent).tint(Color.primary).disabled(busy || s.storageFailed)
                if busy {ProgressView().controlSize(.small)}
                Spacer()
                if s.remoteEnabled {
                    Button(s.tr("停用","Disable")){s.enableCloud(false);verified=false;status=""}.disabled(busy)
                }
                Button(s.tr("移除","Remove"),role:.destructive){confirmRemoval=true}.disabled(busy)
            }
            if !status.isEmpty {
                Label(status,systemImage:verified ? "checkmark.circle":"exclamationmark.circle").font(.callout)
            }
            Text(s.tr("测试会向 Flash 和 Pro 各发一条固定短句，按 API 用量计费。成功后，密钥存进本机钥匙串，并启用当前空间。","Tests send one billed request per model. Success enables this space and stores the key in Keychain."))
            Text(s.tr("对话和部分 Atlas 问题会发给 DeepSeek。已知姓名替换为代号，识别到的医疗、咨询和财务内容留在本机。敏感聊天请先停用。","Chat and some Atlas questions go to DeepSeek. Known names are masked. Detected medical, counseling and financial content stays local. Disable before sensitive conversations."))
            Link(s.tr("DeepSeek 隐私政策","DeepSeek privacy policy"),destination:URL(string:"https://cdn.deepseek.com/policies/zh-CN/deepseek-open-platform-privacy-policy.html")!)
        }.font(.footnote).fixedSize(horizontal:false,vertical:true).padding(24)
        #if os(macOS)
        .frame(width:370)
        #endif
        .onDisappear{operation?.cancel();value=""}
        .alert(s.tr("移除本空间的密钥？","Remove the key from this space?"),isPresented:$confirmRemoval) {
            Button(s.tr("取消","Cancel"),role:.cancel){}
            Button(s.tr("移除","Remove"),role:.destructive) {
                s.enableCloud(false);value="";verified=false
                let space=s.personal
                busy=true
                operation=Task {
                    defer{busy=false}
                    do {
                        try await Task.detached{try MasterKey.commit(nil,space:space)}.value
                        status=s.tr("已移除","Removed")
                    } catch {status=MasterFailure.vault.label(s.en)}
                }
            }
        }
    }
    private func connect() {
        let key=value.clean,space=s.personal
        busy=true;verified=false;status=""
        operation=Task {
            defer{busy=false;value=""}
            do {
                try await DeepSeek().connect(key,personal:space)
                guard !Task.isCancelled,s.inUse else{return}
                s.enableCloud(true);verified=true
                status=s.tr("Flash 和 Pro 已连接","Flash and Pro connected")
            }catch {status=((error as? MasterFailure) ?? .unexpected).label(s.en)}
        }
    }
}
struct MasterSettingsRow:View {
    @EnvironmentObject var s:Store
    @State private var presenting=false
    var body:some View {
        Button{presenting=true} label:{
            HStack {
                Text("DeepSeek");Spacer()
                Text(s.remoteEnabled ? (s.studio.useProChat==true ? "Pro":"Flash"):s.tr("本地","Local"))
                Glyph("chevron.right",12)
            }.frame(height:37)
        }.sheet(isPresented:$presenting){MasterConnection().environmentObject(s)}
    }
}
