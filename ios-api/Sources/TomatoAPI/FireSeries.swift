import Foundation

struct FireEpisode: Codable, Identifiable {
    let id: String
    let season: Int?
    let number: Double
    let title: String?
    var label: String { "Episódio " + number.formatted() }
    var seasonLabel: String { season.map { "Temporada \($0)" } ?? "Temporada não informada" }
}

struct FireSeries: Decodable {
    let episodes: [FireEpisode]
}
