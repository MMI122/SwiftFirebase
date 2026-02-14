**Project Overview**
- **Description:** Simple SwiftUI notes app using Firebase Authentication and Cloud Firestore. Each note is stored with a `userId` so one user cannot see another user's notes.
- **Primary goal:** Demonstrate per-user note isolation in Firestore.

**Features**
- **Sign up / Sign in / Sign out** using Firebase Email/Password auth.
- **Create, list, delete** notes tied to the current authenticated user.
- Firestore listener keeps the UI up-to-date.

**Requirements**
- Xcode with SwiftUI support (iOS/macOS target as configured).
- Firebase SDK added via Swift Package Manager or CocoaPods.
- A Firebase project with **Authentication (Email/Password)** enabled and **Cloud Firestore** created.

**Quick Setup**
1. Open the Xcode workspace/project at [FirebaseProjectLab45App.swift](FirebaseProjectLab45/FirebaseProjectLab45/FirebaseProjectLab45App.swift#L1-L200).
2. Add your `GoogleService-Info.plist` to the app target (the repo already contains a placeholder `GoogleService-Info.plist`).
3. In the Firebase Console enable **Authentication → Sign-in method → Email/Password**.
4. Create a Cloud Firestore database (start in test mode for development, but apply rules below before shipping).
5. Build & run from Xcode. The app calls `FirebaseApp.configure()` in `FirebaseProjectLab45App`.

**How the app enforces per-user isolation (code pointers)**
- New notes are saved with the creator's UID: see [NoteViewModel.swift](FirebaseProjectLab45/FirebaseProjectLab45/NoteViewModel.swift#L1-L200) where `Note` includes `userId` and `addNote(...)` writes `userId`.
- Reading notes uses a Firestore query filtered by the current UID: see `getNotes()` in [NoteViewModel.swift](FirebaseProjectLab45/FirebaseProjectLab45/NoteViewModel.swift#L1-L200) which calls `.whereField("userId", isEqualTo: uid)`.
- Authentication is handled in [AuthViewModel.swift](FirebaseProjectLab45/FirebaseProjectLab45/AuthViewModel.swift#L1-L200).
- UI components: main list in [ContentView.swift](FirebaseProjectLab45/FirebaseProjectLab45/ContentView.swift#L1-L200) and add-note sheet in [AddNoteView.swift](FirebaseProjectLab45/FirebaseProjectLab45/AddNoteView.swift#L1-L200).

**Recommended Firestore Security Rules**

Apply these rules in the Firebase Console to ensure users can only access their own notes (copy into Firestore rules editor):

```js
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /notes/{noteId} {
      allow create: if request.auth != null && request.resource.data.userId == request.auth.uid;
      allow read, update, delete: if request.auth != null && resource.data.userId == request.auth.uid;
    }
  }
}
```

Notes on the rules:
- `create` requires the incoming document's `userId` to match the authenticated user (prevents creating notes on behalf of others).
- `read`, `update`, and `delete` check the stored document's `userId` (prevents access to others' documents).

**Firestore Modes (Test vs Production)**
When creating a Cloud Firestore database you can choose between two modes:

- **Test mode**: Open reads/writes are allowed for a short trial period (Firebase sets this by default when you create a database in test mode). This is convenient for development and quick demos, but it leaves your data publicly writable — do not use it for production. The test-mode open rules typically expire after 30 days, at which point you'll need to set explicit security rules.

- **Production mode**: Starts with a restrictive template that requires authentication (or other rule conditions) before allowing access. This is the safe choice for real users.

What to do:
- For local development or quick testing you may start in **Test mode**, then add the security rules shown above before releasing the app.
- To change modes or apply rules later, open the Firebase Console → Firestore Database → Rules, paste your rules, and publish.
- If you use the Firebase CLI you can deploy rules from a `firestore.rules` file with:

```bash
firebase deploy --only firestore:rules
```

Recommendation: start in test mode only while actively developing; always publish restrictive rules (like the per-user rules above) before distributing your app.

**Running the app**
- Open the project in Xcode and run on a simulator or device.
- Use the email/password fields presented on launch to sign up or sign in (handled in `FirebaseProjectLab45App`).

**Troubleshooting & Tips**
- If notes don't appear, confirm the app is authenticated (`Auth.auth().currentUser` not nil) and Firestore rules allow reads for that user.
- Ensure `GoogleService-Info.plist` is present and added to the app target.
- Check console logs — `Note` actions print success/error messages in `FirestoreManager`.

**Project Structure (key files)**
- [FirebaseProjectLab45App.swift](FirebaseProjectLab45/FirebaseProjectLab45/FirebaseProjectLab45App.swift#L1-L200) — App entry, calls `FirebaseApp.configure()` and shows auth UI or `ContentView`.
- [AuthViewModel.swift](FirebaseProjectLab45/FirebaseProjectLab45/AuthViewModel.swift#L1-L200) — signup/signin/signout logic.
- [NoteViewModel.swift](FirebaseProjectLab45/FirebaseProjectLab45/NoteViewModel.swift#L1-L200) — `Note` model and `FirestoreManager` (add/get/delete).
- [ContentView.swift](FirebaseProjectLab45/FirebaseProjectLab45/ContentView.swift#L1-L200) — main notes list and sign out button.
- [AddNoteView.swift](FirebaseProjectLab45/FirebaseProjectLab45/AddNoteView.swift#L1-L200) — UI to create notes.

**Code snippets-**
Below are the real Swift code snippets used in this project (copied from source files). You can paste these into your reference or use them as examples.

- Note model and Firestore manager ([NoteViewModel.swift](FirebaseProjectLab45/FirebaseProjectLab45/NoteViewModel.swift#L1-L200)):

```swift
import Foundation
import FirebaseFirestore
import FirebaseFirestoreSwift
import FirebaseAuth

struct Note: Identifiable, Codable {
  @DocumentID var id: String?
  var title: String
  var content: String
  var userId: String // Added to track ownership
}

class FirestoreManager: ObservableObject {
  private var db = Firestore.firestore()
  @Published var notes = [Note]()
    
  // Helper to get current logged in user ID
  private var currentUserID: String? {
    return Auth.auth().currentUser?.uid
  }
    
  // Create Note with User ID
  func addNote(title: String, content: String) {
    guard let uid = currentUserID else {
      print("Error: No user logged in")
      return
    }
        
    let newNote = Note(title: title, content: content, userId: uid)
        
    do {
      _ = try db.collection("notes").addDocument(from: newNote)
      print("Note saved for user: \(uid)")
    } catch {
      print("Error adding document: \(error)")
    }
  }
    
  // Read ONLY notes belonging to the logged-in user
  func getNotes() {
    guard let uid = currentUserID else { return }
        
    // Use .whereField to only fetch notes where userId matches current user
    db.collection("notes")
      .whereField("userId", isEqualTo: uid)
      .addSnapshotListener { snapshot, error in
        if let error = error {
          print("Error getting notes: \(error)")
          return
        }
                
        self.notes = snapshot?.documents.compactMap { document in
          try? document.data(as: Note.self)
        } ?? []
      }
  }
    
  // Delete Note
  func deleteNote(note: Note) {
    guard let noteID = note.id else { return }
        
    db.collection("notes").document(noteID).delete { error in
      if let error = error {
        print("Error deleting note: \(error.localizedDescription)")
      } else {
        print("Note \(noteID) deleted successfully")
      }
    }
  }
}
```

- Authentication view model ([AuthViewModel.swift](FirebaseProjectLab45/FirebaseProjectLab45/AuthViewModel.swift#L1-L200)):

```swift
import Foundation
import SwiftUI
import FirebaseAuth

class AuthViewModel: ObservableObject {
  @Published var user: User? = nil
  @Published var isSignedIn: Bool = false

  init() {
    self.user = Auth.auth().currentUser
    self.isSignedIn = user != nil
  }

  func signUp(email: String, password: String) {
    Auth.auth().createUser(withEmail: email, password: password) { result, error in
      if let error = error {
        print("Sign Up Error: \(error.localizedDescription)")
        return
      }
      self.user = result?.user
      self.isSignedIn = true
    }
  }

  func signIn(email: String, password: String) {
    Auth.auth().signIn(withEmail: email, password: password) { result, error in
      if let error = error {
        print("Sign In Error: \(error.localizedDescription)")
        return
      }
      self.user = result?.user
      self.isSignedIn = true
    }
  }

  func signOut() {
    do {
      try Auth.auth().signOut()
      self.user = nil
      self.isSignedIn = false
    } catch {
      print("Sign Out Error: \(error.localizedDescription)")
    }
  }
}
```

- Main UI and add-note view ([ContentView.swift](FirebaseProjectLab45/FirebaseProjectLab45/ContentView.swift#L1-L200), [AddNoteView.swift](FirebaseProjectLab45/FirebaseProjectLab45/AddNoteView.swift#L1-L200)):

```swift
// ContentView.swift
import SwiftUI

struct ContentView: View {
  @StateObject private var firestoreManager = FirestoreManager()
  @State private var showingAddNote = false
  @EnvironmentObject var authViewModel: AuthViewModel

  var body: some View {
    NavigationView {
      VStack {
        List {
          ForEach(firestoreManager.notes) { note in
            HStack {
              VStack(alignment: .leading) {
                Text(note.title).font(.headline)
                Text(note.content).font(.subheadline)
              }
              Spacer()
              Button("Delete") {
                firestoreManager.deleteNote(note: note)
              }
            }
            .swipeActions {
              Button("Edit") {
                // handle editing note (if needed)
                showingAddNote = true
              }
              .tint(.blue)
            }
          }
        }
        .navigationTitle("Notes")
        .navigationBarItems(trailing: Button(action: {
          showingAddNote = true
        }) {
          Image(systemName: "plus")
        })
        .onAppear {
          firestoreManager.getNotes()
        }
        .sheet(isPresented: $showingAddNote, onDismiss: {
          // refresh list automatically when sheet is closed
          firestoreManager.getNotes()
        }) {
          AddNoteView(firestoreManager: firestoreManager)
        }

        Spacer()

        Button(action: {
          authViewModel.signOut()
        }) {
          Text("Sign Out")
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.red)
            .cornerRadius(10)
        }
        .padding(.horizontal)
      }
    }
  }
}

// AddNoteView.swift
import SwiftUI

struct AddNoteView: View {
  @Environment(\.presentationMode) var presentationMode
  @ObservedObject var firestoreManager: FirestoreManager
  @State private var title = ""
  @State private var content = ""
    
  var body: some View {
    NavigationView {
      Form {
        Section(header: Text("Note Details")) {
          TextField("Title", text: $title)
          TextField("Content", text: $content)
        }
                
        Button("Save") {
          if !title.isEmpty {
            firestoreManager.addNote(title: title, content: content)
            presentationMode.wrappedValue.dismiss()
          }
        }
      }
      .navigationTitle("Add Note")
      .navigationBarItems(trailing: Button("Cancel") {
        presentationMode.wrappedValue.dismiss()
      })
    }
  }
}
```

- App entry showing Firebase configuration ([FirebaseProjectLab45App.swift](FirebaseProjectLab45/FirebaseProjectLab45/FirebaseProjectLab45App.swift#L1-L200)):

```swift
import SwiftUI
import Firebase

@main
struct FirebaseProjectLab45App: App {
    
  @StateObject private var viewModel = AuthViewModel()

  @State private var email = ""
  @State private var password = ""

  init()
  {
    FirebaseApp.configure()
    print("Configured Firebase!!!")
        
  }
    
  var body: some Scene {
    WindowGroup {
      VStack {
        if viewModel.isSignedIn {
          ContentView() .environmentObject(viewModel)
                    
        } else {
          TextField("Email", text: $email)
            .textFieldStyle(RoundedBorderTextFieldStyle())
            .padding()
          SecureField("Password", text: $password)
            .textFieldStyle(RoundedBorderTextFieldStyle())
            .padding()
          HStack {
            Button("Sign In") {
              viewModel.signIn(email: email, password: password)
            }
            Button("Sign Up") {
              viewModel.signUp(email: email, password: password)
            }
          }
        }
      }
      .padding()
    }
  }
}
```



