import StateUI

// listing: LocalizationSample
/// A file the folder holds: data, so it reads the same in every language.
struct FileItem: Hashable {
    let name: String
    let modified: CalendarDate
}

/// The document: every word, plural form and date in it follows the nearest localization.
struct ReportView: View {
    @Environment private var res: ReportResources
    @Environment private var localization: Localization<ReportCatalog>
    let fileCount: Int
    let recent: [FileItem]
    let prepared: CalendarDate

    var body: some View {
        VStack {
            Text(res.heading)
                .font(.size(res.headingStyle.size))
                .lineHeight(res.headingStyle.lineHeight)
                .font(.weight(.bold))
            Text(localization.text(res.prepared, prepared))
            Text(localization.text(res.fileCount, fileCount))

            Text(res.recent)
                .font(.weight(.bold))
            ForEach(recent) { file in
                VStack {
                    Text(file.name)
                    Text(localization.date(file.modified, format: .medium))
                        .textColor(Palette.subtle)
                }
            }

            Text(res.footer)
                .font(.size(12))
                .textColor(Palette.subtle)
        }
        .spacing(6)
    }
}
// listing: end
