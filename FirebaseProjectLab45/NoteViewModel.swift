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
