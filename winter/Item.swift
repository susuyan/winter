//
//  Item.swift
//  winter
//
//  Created by 苏苏炎 on 2026/1/25.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
