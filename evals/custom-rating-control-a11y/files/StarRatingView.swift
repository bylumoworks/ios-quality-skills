import SwiftUI

struct StarRatingView: View {
    @Binding var rating: Int
    var maxRating = 5

    var body: some View {
        HStack(spacing: 2) {
            ForEach(1...maxRating, id: \.self) { index in
                Image(systemName: "star.fill")
                    .font(.system(size: 14))
                    .foregroundColor(index <= rating ? .yellow : .gray.opacity(0.3))
                    .scaleEffect(index == rating ? 1.3 : 1.0)
                    .animation(.spring())
                    .onTapGesture { rating = index }
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0).onChanged { value in
                let starWidth: CGFloat = 16
                let newValue = Int(value.location.x / starWidth) + 1
                rating = min(max(newValue, 1), maxRating)
            }
        )
    }
}

struct ReviewComposer: View {
    @State private var rating = 0
    @State private var text = ""

    var body: some View {
        VStack(alignment: .leading) {
            Text("Rate this recipe").font(.system(size: 17, weight: .semibold))
            StarRatingView(rating: $rating)
            TextEditor(text: $text).frame(height: 120)
            Button("Post") { }
                .disabled(rating == 0)
        }
        .padding()
    }
}
