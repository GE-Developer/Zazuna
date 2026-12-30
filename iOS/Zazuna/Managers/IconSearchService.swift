//
//  IconSearchService.swift
//  Zazuna
//
//  Created by GE-Developer
//

import Foundation

struct IconSearchService {
    private let endpoint = Plist.get(.iconSearchURL)
    private let limit = 8
    
    func search(_ name: String, region: String) async -> [IconSuggestion] {
        guard
            let url = url(for: name, region: region),
            let (data, response) = try? await URLSession.shared.data(from: url),
            (response as? HTTPURLResponse)?.statusCode == 200
        else { return [] }
        
        return decode(data)
    }
    
    func decode(_ data: Data) -> [IconSuggestion] {
        let results = (try? JSONDecoder().decode(Response.self, from: data))?.results ?? []
        var known: Set<String> = []
        
        return results.compactMap { app in
            let iconURL = app.artworkUrl512.replacing("512x512bb", with: "256x256bb")
            guard known.insert(iconURL).inserted else { return nil }
            return IconSuggestion(bundleID: app.bundleId, name: app.trackName, icon: .image(url: iconURL))
        }
    }
    
    private func url(for name: String, region: String) -> URL? {
        var components = URLComponents(string: endpoint)
        components?.queryItems = [
            URLQueryItem(name: "term", value: name),
            URLQueryItem(name: "entity", value: "software"),
            URLQueryItem(name: "country", value: region),
            URLQueryItem(name: "limit", value: String(limit))
        ]
        return components?.url
    }
}

private struct Response: Decodable {
    let results: [App]
    
    struct App: Decodable {
        let trackName: String
        let bundleId: String
        let artworkUrl512: String
    }
}
