import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SocialVerseBackend {
  static final FirebaseAuth auth = FirebaseAuth.instance;
  static final FirebaseFirestore db = FirebaseFirestore.instance;

  static String? get currentUid => auth.currentUser?.uid;

  // ==========================================
  // 1. المصادقة والبروفايل (بديل handle_new_user)
  // ==========================================

  /// إنشاء حساب لأول مرة + إنشاء البروفايل تلقائياً بنفس مسار الدخول العادي
  static Future<UserCredential> signUp({
    required String email,
    required String password,
    String name = 'مستخدم',
  }) async {
    final cleanEmail = email.trim();
    final cleanName = name.trim().isEmpty ? 'مستخدم' : name.trim();

    final credential = await auth.createUserWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );

    final uid = credential.user!.uid;
    await ensureProfile(uid: uid, email: cleanEmail, name: cleanName);
    return credential;
  }

  /// تسجيل دخول عادي + ضمان وجود البروفايل إذا لم يكن موجوداً
  static Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();

    final credential = await auth.signInWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );

    final uid = credential.user!.uid;
    await ensureProfile(uid: uid, email: cleanEmail);
    return credential;
  }

  /// إنشاء مستند البروفايل في Firestore إذا لم يكن موجوداً
  static Future<void> ensureProfile({
    required String uid,
    required String email,
    String? name,
  }) async {
    final ref = db.collection('profiles').doc(uid);
    final snap = await ref.get();

    if (!snap.exists) {
      await ref.set({
        'email': email,
        'name': (name != null && name.isNotEmpty) ? name : 'مستخدم',
        'bio': '',
        'gradient': 0,
        'emoji': '',
        'onboarded': true,
        'default_audience': 'everyone',
        'who_can_message': 'everyone',
        'allow_requests': true,
        'show_friends': true,
        'allow_comments': true,
        'notifications': true,
        'created_at': FieldValue.serverTimestamp(),
      });
    }
  }

  /// تحديث بيانات أو إعدادات البروفايل
  static Future<void> updateProfile(Map<String, dynamic> data) async {
    final uid = currentUid;
    if (uid == null) throw Exception('المستخدم غير مسجل الدخول');

    await db.collection('profiles').doc(uid).set(
          data,
          SetOptions(merge: true),
        );
  }

  /// قراءة بروفايل مستخدم معين
  static Future<DocumentSnapshot>> getProfile(String uid) {
    return db.collection('profiles').doc(uid).get();
  }

  static Future<void> signOut() async {
    await auth.signOut();
  }

  // ==========================================
  // 2. المجموعات (groups)
  // ==========================================

  static Future<DocumentReference>> createGroup({
    required String name,
    String description = '',
  }) async {
    final uid = currentUid;
    if (uid == null) throw Exception('المستخدم غير مسجل الدخول');

    return db.collection('groups').add({
      'owner_id': uid,
      'name': name.trim(),
      'description': description.trim(),
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  static Stream<QuerySnapshot>> groupsStream() {
    return db
        .collection('groups')
        .orderBy('created_at', descending: true)
        .snapshots();
  }

  // ==========================================
  // 3. المنشورات (posts)
  // ==========================================

  static Future<DocumentReference>> createPost({
    required String text,
    String audience = 'everyone',
    String? groupId,
    String? linkedPostId,
  }) async {
    final uid = currentUid;
    if (uid == null) throw Exception('المستخدم غير مسجل الدخول');

    return db.collection('posts').add({
      'author_id': uid,
      'text': text.trim(),
      'audience': audience,
      'group_id': groupId,
      'linked_post_id': linkedPostId,
      'shares': 0,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  static Stream<QuerySnapshot>> postsStream() {
    return db
        .collection('posts')
        .orderBy('created_at', descending: true)
        .snapshots();
  }

  static Future<void> incrementShares(String postId) async {
    await db.collection('posts').doc(postId).update({
      'shares': FieldValue.increment(1),
    });
  }

  static Future<void> deletePost(String postId) async {
    await db.collection('posts').doc(postId).delete();
  }

  // ==========================================
  // 4. التعليقات (comments)
  // ==========================================

  static Future<DocumentReference>> addComment({
    required String postId,
    required String text,
  }) async {
    final uid = currentUid;
    if (uid == null) throw Exception('المستخدم غير مسجل الدخول');

    return db.collection('comments').add({
      'post_id': postId,
      'author_id': uid,
      'text': text.trim(),
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  static Stream<QuerySnapshot>> commentsStream(
    String postId,
  ) {
    return db
        .collection('comments')
        .where('post_id', isEqualTo: postId)
        .orderBy('created_at', descending: false)
        .snapshots();
  }

  // ==========================================
  // 5. الإشعارات (notifications)
  // ==========================================

  static Future<DocumentReference>> sendNotification({
    required String toId,
    String type = 'info',
    required String text,
  }) async {
    return db.collection('notifications').add({
      'to_id': toId,
      'type': type,
      'text': text.trim(),
      'is_read': false,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  static Stream<QuerySnapshot>> notificationsStream(
    String userId,
  ) {
    return db
        .collection('notifications')
        .where('to_id', isEqualTo: userId)
        .orderBy('created_at', descending: true)
        .snapshots();
  }

  static Future<void> markNotificationRead(String notificationId) async {
    await db.collection('notifications').doc(notificationId).update({
      'is_read': true,
    });
  }
}
