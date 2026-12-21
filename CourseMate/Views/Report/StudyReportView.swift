import SwiftUI

struct StudyReportView: View {
    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "暂无学习记录",
                systemImage: "chart.bar.doc.horizontal",
                description: Text("完成练习后，这里会显示测验次数、平均正确率和需要复习的薄弱知识点。")
            )
            .navigationTitle("复习记录")
        }
    }
}

#Preview {
    StudyReportView()
}
