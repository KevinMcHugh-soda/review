import ReviewCore
import SwiftUI

/// One opened pull request in the sidebar: its title and author once known,
/// the number and repository until then.
struct PullRequestRow: View {
    let reference: PullRequestReference
    let session: ReviewSession?
    let summary: PullRequestSummary?

    /// The summary first, as Refresh updates it; a loaded session keeps what
    /// it had when it loaded.
    private var title: String? { summary?.title ?? session?.review?.pullRequest.title }
    private var author: String? { summary?.author ?? session?.review?.pullRequest.author }

    private var byline: String {
        guard let author else { return reference.description }
        return "\(author) · \(reference.repository)#\(reference.number)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: Theme.tightSpacing) {
                Text(title ?? "#\(reference.number)")
                    .font(Theme.Fonts.rowTitle)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if summary?.isApproved == true {
                    ApprovedMark()
                }
            }
            Text(byline)
                .font(Theme.Fonts.meta)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .help(title ?? reference.description)
    }
}
