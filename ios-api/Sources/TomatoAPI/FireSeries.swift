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
    let format: String?
    let relations: Relations?

    struct Relations: Decodable {
        let items: [FireHomeAnimeReference]
    }

    private enum CodingKeys: String, CodingKey { case episodes, format, relations }
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        episodes = try container.decode([FireEpisode].self, forKey: .episodes)
        format = try? container.decodeIfPresent(String.self, forKey: .format)
        relations = try? container.decodeIfPresent(Relations.self, forKey: .relations)
    }
}
