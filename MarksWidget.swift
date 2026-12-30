import Foundation
import WidgetKit
import SwiftUI

struct Counts:TimelineEntry {
    let date:Date
    let counts:[Int]?
    let arabic:Bool
}
struct Provider:TimelineProvider {
    func placeholder(in context:Context) -> Counts { Counts(date:Date(),counts:[2,3],arabic:false) }
    func getSnapshot(in context:Context,completion:@escaping (Counts)->Void) {
        completion(context.isPreview ? placeholder(in:context) : entry())
    }
    func entry() -> Counts {
        let dir = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:"group.studio.maded.ProgresPro")
        let url = dir?.appendingPathComponent("counts.json")
        let data = url.flatMap { try? Data(contentsOf:$0) }
        let counts = data.flatMap { try? JSONDecoder().decode([Int].self,from:$0) }
        return Counts(date:Date(),counts:counts,arabic:counts?.last == 1 && counts?.count == 3)
    }
    func getTimeline(in context:Context,completion:@escaping (Timeline<Counts>)->Void) {
        completion(Timeline(entries:[entry()],policy:.after(Date(timeIntervalSinceNow:3600))))
    }
}
@main struct MarksWidget:Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"ProgresMarks",provider:Provider()) { entry in
            VStack(alignment:.leading,spacing:6) {
                Label("Progres Pro",systemImage:"graduationcap.fill").font(.caption.bold())
                if let c = entry.counts,c.count >= 2 {
                    Text("\(c[0]+c[1])").font(.largeTitle.bold()).privacySensitive()
                    Text(entry.arabic ? "الامتحانات · \(c[0])" : "Exams · \(c[0])").privacySensitive()
                    Text(entry.arabic ? "الفروض · \(c[1])" : "Assessment · \(c[1])").privacySensitive()
                } else {
                    Text("Open Progres Pro").font(.headline)
                }
            }.font(.caption).foregroundStyle(Color(red:0.04,green:0.2,blue:0.16))
            .frame(maxWidth:.infinity,alignment:.leading)
            .containerBackground(for:.widget) { Color(red:0.65,green:0.9,blue:0.8) }
        }.configurationDisplayName("Progres Pro").description("Released marks").supportedFamilies([.systemSmall,.systemMedium])
    }
}
