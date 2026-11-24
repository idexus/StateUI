// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

// `@State`, the one declaration of mutable state, the UI thread's. A write asks
// the views that read it for a render.
// Design: docs/design/core/state.md#storage-and-box

/// A mutable piece of state, owned by whoever declares it.
///
///     struct CounterPage: View {
///         @State private var counter = 0
///         …
///     }
///
/// Writing asks the views that read it for a render, and a write nobody reads
/// asks for nothing. A view's state survives the view being rebuilt for as long
/// as the element keeps its key and its view type; leaving the tree ends it.
/// State on the application lives as long as the app does. It belongs to the UI
/// thread - `MainActor`; another thread writes it with `$state.post`.
@propertyWrapper
@MainActor
public final class State<Value> {
    /// Where the value lives, across every render.
    @usableFromInline private(set) var storage: Storage

    /// What pairs this state with the scene it is built in - a `SceneKey` state only
    /// (SceneRecord.swift).
    private var sceneClaim: ((SceneRecord) -> Void)?

    /// The one initializer the others go through, and the only place a storage is
    /// made.
    init(making value: @escaping () -> Value) {
        storage = Storage(value)
    }

    /// State holding `initialValue` - the way to declare it at file scope, where a
    /// property wrapper is not allowed: `let counter = State(0)`, read and written as
    /// `counter.wrappedValue`.
    ///
    /// The expression runs when the value is first wanted, and a state that adopts
    /// another's storage never wants it.
    public convenience init(_ initialValue: @autoclosure @escaping () -> Value) {
        self.init(making: initialValue)
    }

    /// What `@State private var counter = 0` calls. The expression runs when the
    /// value is first wanted.
    public convenience init(wrappedValue: @autoclosure @escaping () -> Value) {
        self.init(making: wrappedValue)
    }

    /// State holding `value`, whatever it is - what Observable.swift's
    /// initializers delegate to without resolving back to themselves.
    convenience init(holding value: @autoclosure @escaping () -> Value) {
        self.init(making: value)
    }

    /// The value. Writing asks the views that read it for a render; reading records
    /// a dependency while a view is built and costs nearly nothing elsewhere.
    ///
    /// On `MainActor`, `counter += 1` is one step nothing else runs inside; from
    /// another thread, `$counter.post { $0 + 1 }`.
    @inlinable
    public var wrappedValue: Value {
        get {
            storage.noteRead()
            return storage.value
        }
        set {
            guard storage.admitsWrite(newValue) else { return }

            storage.write(newValue)
            storage.askForRender()
        }
    }

    /// What `$counter` gives: this state, for something else to borrow.
    ///
    /// Hand it to a child that writes it (`@Binding`), to a control that shows it
    /// and writes it back (`TextField($name)`), to a modifier the host carries it
    /// through (`.opacity($fade)`), or to an engine that follows it. Handing it over
    /// reads nothing, so it makes nobody a reader. One field of a record is lent
    /// the same way: `TextField($draft.title)`.
    public var projectedValue: Binding<Value> { Binding(self) }

    // Declared in the class body: the compiler passes over it in an extension.
    // Design: docs/design/core/state.md#model-state
    /// How a `@State` declared inside a class is read and written:
    ///
    ///     final class Profile {
    ///         @State var name = ""
    ///         @State var visits = 0
    ///     }
    ///
    /// Each property behaves as a `@State` in a view does: a read at build records
    /// that property and a write names it, so `profile.visits += 1` rebuilds the
    /// closures that read `visits` and none that read `name`. The model's own
    /// `$name` is that property's state, which a control takes; `$profile.name`
    /// reaches the property through the state holding the model, whichever
    /// model that state holds.
    ///
    /// - Parameters:
    ///   - model: the object the property belongs to.
    ///   - wrappedKeyPath: the property, as the author declared it.
    ///   - storageKeyPath: this state, behind it.
    @inlinable
    public static subscript<Model: AnyObject>(
        _enclosingInstance model: Model,
        wrapped wrappedKeyPath: ReferenceWritableKeyPath<Model, Value>,
        storage storageKeyPath: ReferenceWritableKeyPath<Model, State<Value>>
    ) -> Value {
        get {
            let state = model[keyPath: storageKeyPath]
            state.name(within: model)
            return state.wrappedValue
        }
        set {
            let state = model[keyPath: storageKeyPath]
            state.name(within: model)
            state.wrappedValue = newValue
        }
    }

    /// The object that is this state: the storage, which every rebuilt box adopts.
    var lender: AnyObject { storage }
}

extension State where Value: Walked {
    /// State declared with its journey's law - how this value animates wherever it
    /// is shown.
    ///
    ///     @State(motion: .spring()) private var lift = 1.0    // a spring, wherever it is shown
    ///     @State(motion: .none) private var box = Rect.zero    // lands at once, wherever it is written
    ///
    /// The value's own law comes ahead of the application's and the
    /// library's, and `$x.journey.setMotion(_:)` changes it later.
    ///
    /// - Parameters:
    ///   - wrappedValue: what the state holds, and where the journey starts.
    ///   - motion: the law the value animates under.
    public convenience init(wrappedValue: @autoclosure @escaping () -> Value, motion: Motion) {
        self.init(making: wrappedValue)

        storage.law = motion
    }

    /// State an engine of the application's animates: a write moves only where
    /// the value is going, the host animates nothing, and the engine registered
    /// with `.engine(animating:)` says where the value is and how fast it goes,
    /// frame by frame.
    ///
    ///     @State(animatedBy: .engine) private var ball = 0.0
    ///
    ///     Rectangle()
    ///         .translationY($ball)
    ///         .engine(animating: $ball) { cycle, motion in
    ///             let seconds = cycle.elapsedSeconds
    ///             // A spring towards the destination, damped by the speed.
    ///             let pull = (motion.destination - motion.value) * 180 - motion.velocity * 24
    ///             let velocity = motion.velocity + pull * seconds
    ///             let value = motion.value + velocity * seconds
    ///             guard abs(motion.destination - value) > 0.5 || abs(velocity) > 1 else {
    ///                 motion.finish()
    ///                 return .wait
    ///             }
    ///             motion.update(value: value, velocity: velocity)
    ///             return .again
    ///         }
    ///
    /// Who animates a state is settled here: the host is told at its first
    /// crossing, and the state takes no law later.
    ///
    /// - Parameters:
    ///   - wrappedValue: what the state holds, and where the journey starts.
    ///   - owner: who animates it.
    public convenience init(wrappedValue: @autoclosure @escaping () -> Value, animatedBy owner: AnimationOwner) {
        self.init(making: wrappedValue)

        switch owner {
        case .engine: storage.law = .custom
        }
    }
}

extension State where Value: PersistentValue {
    /// State the application keeps: the same state, under a name, still there on
    /// the next launch.
    ///
    ///     @State(persistentKey: .lastGroup) private var group = 0
    ///
    /// The value written here is what the state holds when the store has nothing
    /// under the name. Reading and writing are what they are on any `@State`:
    /// nothing is awaited, the host reads the store as the state is first made,
    /// and a write reaches the store by itself. Two views declaring one key share
    /// the state.
    ///
    /// - Parameters:
    ///   - wrappedValue: what the state holds when the store has nothing.
    ///   - persistentKey: the name it is kept under, of this state's type.
    public convenience init(
        wrappedValue: @autoclosure @escaping () -> Value,
        persistentKey key: PersistentKey<Value>
    ) {
        self.init(making: wrappedValue)

        // One claim, one hold: the key's standing storage, or this one adopted; what the store holds lands now or
        // when the host's reader comes.
        // Design: docs/design/core/state.md#kept-state
        let own = storage

        if let shared = PersistentStore.shared.claim(
            key,
            orAdopt: own,
            landing: { held in
                if let value = Value(persistentValue: held) {
                    own.land(kept: value)
                }
            }) as? Storage {
            storage = shared
        }

        storage.keep = { PersistentStore.shared.record(key, $0.persistentValue) }
    }
}

extension State where Value: Codable {
    /// State a scene keeps: the same state, under a name, handed back with its scene
    /// when the system restores the application's windows.
    ///
    ///     @State(sceneKey: .section) private var section = 0
    ///
    /// Each scene has its own value under the name, written down as text, and a
    /// new scene starts from the value written here. Declared outside every scene
    /// it is an ordinary state. A value every scene shares is `persistentKey:`
    /// instead.
    ///
    /// - Parameters:
    ///   - wrappedValue: what the state holds in a scene that kept nothing.
    ///   - sceneKey: the name it is kept under, of this state's type.
    public convenience init(
        wrappedValue: @autoclosure @escaping () -> Value,
        sceneKey key: SceneKey<Value>
    ) {
        self.init(making: wrappedValue)

        // Paired with its scene by the build that finds it there.
        // Design: docs/design/core/state.md#scene-kept-state
        sceneClaim = { [unowned self] record in self.claim(key, in: record) }

        // And at once where it is made inside a scene's build - a model's state.
        if let record = OpenScenes.shared.building {
            claim(key, in: record)
        }
    }

    /// Pairs this state with the scene it is built in: the scene's storage for the
    /// key, with what the platform kept landed, and the scene as where it is kept.
    private func claim(_ key: SceneKey<Value>, in record: SceneRecord) {
        let own = storage

        if let kept = record.claim(
            key.key,
            orAdopt: own,
            landing: { held in
                if let text = held.string, let value = ValueText.read(Value.self, from: text) {
                    own.land(kept: value)
                }
            }) as? Storage {
            storage = kept
        }

        storage.keep = { [weak record] value in
            guard let text = try? ValueText.write(value) else {
                return complain("'\(key.name)' holds a value its scene cannot write down: it is not kept")
            }
            record?.record(key.key, .string(text))
        }
    }
}

extension State: SceneClaiming {
    func claimScene(_ record: SceneRecord) {
        sceneClaim?(record)
    }
}

extension State {
    /// Names every state the model holds by its property, once per model, on the
    /// first touch of any of them.
    /// Design: docs/design/core/state.md#model-state
    @usableFromInline
    func name(within model: AnyObject) {
        guard storage.origin == nil else { return }

        var mirror: Mirror? = Mirror(reflecting: model)

        while let level = mirror {
            for child in level.children {
                if let label = child.label, let box = child.value as? AnyModelState {
                    box.name(once: BuildScope.readable(label))
                }
            }

            mirror = level.superclassMirror
        }

        // Named by now; the fallback word stops the mirror being taken again.
        storage.name(once: "state")
    }
}

/// A `@State` of any value, as a model's naming reflection meets it.
@MainActor
protocol AnyModelState: AnyObject {
    /// Names the storage where nothing has yet.
    func name(once name: String)
}

extension State: AnyModelState {
    func name(once name: String) {
        storage.name(once: name)
    }
}

extension State: StateBox {
    /// Whether the storage has its name.
    var isNamed: Bool { storage.origin != nil }

    /// Tells the storage what the author calls it, tidied from the walk's path.
    func named(_ path: String) {
        storage.origin = BuildScope.readable(path)
    }

    /// Takes over the other box's storage - how a view's `@State` survives the view
    /// being rebuilt. Shared, not copied, so a suspended handler's write lands.
    /// Design: docs/design/core/state.md#storage-and-box
    func adopt(from other: AnyObject) {
        guard let other = other as? State<Value>, other !== self else { return }

        storage.giveUp(for: other.storage)
        storage = other.storage
    }
}

extension State where Value: StateValue {
    /// The image the host carries this state on, whichever shape - what a test
    /// reaches for where an application writes `$x`.
    var image: HostStorage { storage.image ?? storage.carry()! }

    /// The number the host quotes this state by; asking has the host carry it.
    var number: Int32 { Renderer.shared.number(for: image) }
}
