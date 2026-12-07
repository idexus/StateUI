// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

#if os(iOS)
import UIKit
import MapKit
@_spi(Host) import StateUI
@_spi(Host) import StateUIHost
@_spi(Host) import StateUIApple
@testable import StateUIUIKit
@_spi(Host) import StateUIConformance

/// A map and its markers as MapKit holds them: the region shown, the imagery drawn and what the user may do; a marker's
/// annotation and the marker MapKit drew for it; a tap on the map, a marker selected, its details opened.
extension UIKitDriver {
    /// What MapKit's map holds of `property`; nil for what is not the map's.
    func mapHolds(_ property: PropertyKey, _ map: UIKitMapView) -> MemberValue? {
        switch property {
        case .region: map.shownRegion.memberValue
        case MapContract.imagery.token: map.shownImagery.memberValue
        case .showsTraffic: map.showsTrafficNow.memberValue
        case .isScrollEnabled: map.isScrollEnabled.memberValue
        case .isZoomEnabled: map.isZoomEnabled.memberValue
        case .showsUserLocation: map.showsUserLocation.memberValue
        default: nil
        }
    }

    /// What MapKit holds of a marker: its annotation's title, subtitle and place, and the meaning its marker shows.
    func markerHolds(_ property: PropertyKey, _ element: MountedElement) throws -> MemberValue? {
        let (map, pin) = try mapPin(element)
        switch property {
        case TextElementContract.text.token: return pin.title?.memberValue
        case MapMarkerContract.subtitle.token: return pin.subtitle?.memberValue
        case .location: return MapLocation(latitude: pin.coordinate.latitude,
            longitude: pin.coordinate.longitude).memberValue
        case MapMarkerContract.meaning.token:
            let tint = try marker(of: pin, on: map).markerTintColor
            let meanings: [MapMarkerMeaning] = [.generic, .place, .saved, .searchResult]
            return meanings.first { UIKitMapView.tint(MapMarkerLook($0).hue) == tint }?.memberValue
        default: throw DriverCannot("read \(property.memberName) of a MapMarker")
        }
    }

    /// Chooses a marker as a tap on its marker does, or opens its details as a tap on its callout's button does.
    func performOnMarker(_ act: DriverAction, _ element: MountedElement) throws {
        let (map, pin) = try mapPin(element)
        switch act {
        case .activate: map.selectAnnotation(pin, animated: false)
        case .open:
            let marker = try marker(of: pin, on: map)
            guard let details = marker.rightCalloutAccessoryView as? UIControl else {
                throw DriverCannot("open the details of a pin whose callout has no button")
            }
            map.mapView(map, annotationView: marker, calloutAccessoryControlTapped: details)
        default: throw DriverCannot(act, on: element)
        }
    }

    /// The map a marker stands on, and MapKit's annotation for it.
    private func mapPin(_ element: MountedElement) throws -> (UIKitMapView, MapKitMarker) {
        guard let runtime, let map = (element.parent?.native as? UIKitElement)?.view as? UIKitMapView,
              let pin = map.pin(of: ControlChild(element.asChild(in: runtime.runtime)))
        else { throw DriverCannot("find a MapMarker on its map") }
        return (map, pin)
    }

    /// The marker MapKit drew for `pin`.
    private func marker(of pin: MapKitMarker, on map: UIKitMapView) throws -> MKMarkerAnnotationView {
        for _ in 0..<50 {
            guard map.view(for: pin) == nil else { break }
            step()
        }
        guard let marker = map.view(for: pin) as? MKMarkerAnnotationView else {
            throw DriverCannot("read the marker of a pin MapKit has not drawn")
        }
        return marker
    }
}
#endif
