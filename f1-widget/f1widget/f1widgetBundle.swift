//
//  f1widgetBundle.swift
//  f1widget
//
//  Created by Iqbal Rahman on 2026-07-14.
//

import WidgetKit
import SwiftUI

@main
struct f1widgetBundle: WidgetBundle {
    var body: some Widget {
        DriverResultWidget()
        NextRaceWidget()
        SeasonOverviewWidget()
    }
}
