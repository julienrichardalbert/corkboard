import SwiftUI

/// A stand-in for SwiftUI's `@State`.
///
/// Recent SwiftUI versions implement `@State` with a compiler plugin that ships only
/// with full Xcode, so `@State` fails to build with the Command Line Tools alone.
/// This wraps SwiftUI's `State` type directly and behaves the same way.
@propertyWrapper
struct ViewState<Value>: DynamicProperty {
    private var storage: State<Value>

    init(wrappedValue: Value) {
        storage = State(initialValue: wrappedValue)
    }

    var wrappedValue: Value {
        get { storage.wrappedValue }
        nonmutating set { storage.wrappedValue = newValue }
    }

    var projectedValue: Binding<Value> { storage.projectedValue }
}
