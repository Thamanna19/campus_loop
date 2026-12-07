
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ListingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // PUBLISH A NEW LISTING
  Future<void> addListing({
    required String title,
    required String description,
    required String category,
    required String type,
    required String price,
    required String duration,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    await _firestore.collection('listings').add({
      'title': title.trim(),
      'description': description.trim(),
      'category': category,
      'type': type,
      'price': price,
      'duration': duration,
      'ownerId': user.uid,
      'ownerName': user.displayName ?? 'Campus Member',
      'ownerEmail': user.email ?? '',
      'createdAt': FieldValue.serverTimestamp(),
      'isAvailable': true,
    });
  }

  // FETCH AVAILABLE LISTINGS IN REAL TIME
  Stream<QuerySnapshot<Map<String, dynamic>>> getListings() {
    return _firestore
        .collection('listings')
        .where('isAvailable', isEqualTo: true)
        .snapshots();
  }

  // UPDATE AN EXISTING LISTING
  Future<void> updateListing({
    required String listingId,
    required String title,
    required String description,
    required String category,
    required String type,
    required String price,
    required String duration,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    final listingRef = _firestore.collection('listings').doc(listingId);
    final listingDoc = await listingRef.get();

    if (!listingDoc.exists ||
        listingDoc.data()?['ownerId'] != user.uid) {
      throw Exception('You cannot edit this listing.');
    }

    await listingRef.update({
      'title': title.trim(),
      'description': description.trim(),
      'category': category,
      'type': type,
      'price': price,
      'duration': duration,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // DELETE AN EXISTING LISTING
  Future<void> deleteListing(String listingId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    final listingRef = _firestore.collection('listings').doc(listingId);
    final listingDoc = await listingRef.get();

    if (!listingDoc.exists ||
        listingDoc.data()?['ownerId'] != user.uid) {
      throw Exception('You cannot delete this listing.');
    }

    await listingRef.delete();
  }

  // UPDATE LISTING AVAILABILITY
  Future<void> updateAvailability({
    required String listingId,
    required bool isAvailable,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Please log in first.');
    }

    final listingRef = _firestore.collection('listings').doc(listingId);
    final listingDoc = await listingRef.get();

    if (!listingDoc.exists ||
        listingDoc.data()?['ownerId'] != user.uid) {
      throw Exception('You cannot update this listing.');
    }

    await listingRef.update({
      'isAvailable': isAvailable,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
