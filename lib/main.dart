import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'listing_service.dart';
import 'firebase_service.dart';
import 'auth_gate.dart';

import 'dart:async';

import 'chat_screen.dart';
import 'chat_service.dart';
import 'payments_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseService.initialize();
  runApp(const CampusLoopApp());
}

// COLORS
const Color primary = Color(0xFF52796F);
const Color background = Color(0xFFFAF9F6);
const Color dark = Color(0xFF252A28);
const Color muted = Color(0xFF858B86);
const Color softGreen = Color(0xFFE9F0EB);

// APP
class CampusLoopApp extends StatelessWidget {
  const CampusLoopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'CampusLoop',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorScheme: ColorScheme.fromSeed(seedColor: primary),
        fontFamily: 'Roboto',
      ),
      home: const AuthGate(home: CampusHome()),
    );
  }
}

// LISTING MODEL

class Listing {
  String title;
  String description;
  String type;
  String category;
  String owner;
  String price;
  String duration;
  IconData icon;
  Color color;
  bool saved;
bool isAvailable;

  // New fields for Firebase chat
  String? listingId;
  String? ownerId;

  Listing({
    this.isAvailable = true,
    required this.title,
    required this.description,
    required this.type,
    required this.category,
    required this.owner,
    required this.price,
    required this.duration,
    required this.icon,
    required this.color,
    this.saved = false,
    this.listingId,
    this.ownerId,
  });
}

// MAIN SCREEN
class CampusHome extends StatefulWidget {
  const CampusHome({super.key});

  @override
  State<CampusHome> createState() => _CampusHomeState();
}

class _CampusHomeState extends State<CampusHome> {
  int currentTab = 0;
  String selectedCategory = 'All';
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? listingsSubscription;

  final searchController = TextEditingController();

  final List<String> categories = [
    'All',
    'Lend',
    'Borrow',
    'Free',
    'Share',
    'Rent',
    'Requests',
  ];

  final List<Listing> listings = [
    Listing(
      title: 'Scientific Calculator',
      description: 'Casio calculator in excellent condition. Available for temporary use.',
      type: 'Lend',
      category: 'Electronics',
      owner: 'Ananya',
      price: 'Free',
      duration: '3 days',
      icon: Icons.calculate_outlined,
      color: const Color(0xFFE9E1D5),
    ),
    Listing(
      title: 'Engineering Textbooks',
      description: 'Giving away my first-year engineering textbooks. Hope someone finds them useful!',
      type: 'Free',
      category: 'Books',
      owner: 'Rahul',
      price: 'Free',
      duration: 'Giveaway',
      icon: Icons.menu_book_outlined,
      color: const Color(0xFFE6E1EE),
    ),
    Listing(
      title: 'DSA Study Notes',
      description:
          'Sharing my handwritten notes for data structures and algorithms.',
      type: 'Share',
      category: 'Study Materials',
      owner: 'Sanjana',
      price: 'Free',
      duration: 'Permanent',
      icon: Icons.description_outlined,
      color: const Color(0xFFDDE9E2),
    ),
    Listing(
      title: 'College Backpack',
      description: 'Good condition backpack available for rent.',
      type: 'Rent',
      category: 'Accessories',
      owner: 'Karthik',
      price: '₹50/day',
      duration: 'Flexible',
      icon: Icons.backpack_outlined,
      color: const Color(0xFFEDE3D8),
    ),
    Listing(
      title: 'Need a Laptop Stand',
      description: 'Looking for a laptop stand for my study desk. Please let me know if anyone has one.',
      type: 'Requests',
      category: 'Accessories',
      owner: 'Meghana',
      price: 'Any',
      duration: 'Request',
      icon: Icons.laptop_outlined,
      color: const Color(0xFFDDE9F0),
    ),
    Listing(
      title: 'Wireless Mouse',
      description:
          'You can borrow my wireless mouse whenever I am not using it.',
      type: 'Borrow',
      category: 'Electronics',
      owner: 'Arjun',
      price: 'Free',
      duration: '2 days',
      icon: Icons.mouse_outlined,
      color: const Color(0xFFE5E9D9),
    ),
  ];

  @override
  void initState() {
    super.initState();

    listingsSubscription = ListingService().getListings().listen(
      (snapshot) {
        if (!mounted) return;

        final firestoreListings = snapshot.docs.map((doc) {
          final data = doc.data();

          final category = data['category'] ?? 'Other';

          IconData itemIcon;

          switch (category) {
            case 'Books':
              itemIcon = Icons.menu_book_outlined;
              break;
            case 'Electronics':
              itemIcon = Icons.devices_outlined;
              break;
            case 'Accessories':
              itemIcon = Icons.shopping_bag_outlined;
              break;
            case 'Study Materials':
              itemIcon = Icons.description_outlined;
              break;
            default:
              itemIcon = Icons.inventory_2_outlined;
          }

          return Listing(
            isAvailable: data['isAvailable'] ?? true,
            listingId: doc.id,
            ownerId: data['ownerId'] as String?,
            title: data['title'] ?? 'Untitled',
            description: data['description'] ?? '',
            type: data['type'] ?? 'Lend',
            category: category,
            owner: data['ownerName'] ?? 'Campus Member',
            price: data['price'] ?? 'Negotiable',
            duration: data['duration'] ?? 'Flexible',
            icon: itemIcon,
            color: softGreen,
          );
        }).toList();

        setState(() {
          // Remove old Firestore listings before refreshing.
          listings.removeWhere((item) => item.listingId != null);

          // Add the latest Firestore listings.
          listings.insertAll(0, firestoreListings);
        });
      },
      onError: (error) {
        debugPrint('Error loading listings: $error');
      },
    );
  }

  List<Listing> get filteredListings {
    return listings.where((item) {
      final categoryMatch =
          selectedCategory == 'All' || item.type == selectedCategory;

      final query = searchController.text.toLowerCase();

      final searchMatch =
          item.title.toLowerCase().contains(query) ||
          item.description.toLowerCase().contains(query) ||
          item.category.toLowerCase().contains(query);

      final savedMatch = currentTab != 2 || item.saved;

      return categoryMatch && searchMatch && savedMatch;
    }).toList();
  }

  // CREATE LISTING AND SAVE TO FIRESTORE

  Future<void> createListing(
    String title,
    String description,
    String type,
    String category,
    String price,
    String duration,
  ) async {
    final finalPrice = type == 'Free' || type == 'Share'
        ? 'Free'
        : price.isEmpty
        ? 'Negotiable'
        : price;

    final finalDuration = type == 'Requests' ? 'Request' : duration;

    await ListingService().addListing(
      title: title,
      description: description,
      type: type,
      category: category,
      price: finalPrice,
      duration: finalDuration,
    );

    if (!mounted) return;

    setState(() {
      selectedCategory = 'All';
      currentTab = 0;
      searchController.clear();
    });
  } // Closes createListing()

  @override
  void dispose() {
    listingsSubscription?.cancel();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: currentTab,
          children: [
            homeScreen(),
            exploreScreen(),
            savedScreen(),
            inboxScreen(),
            profileScreen(),
          ],
        ),
      ),
      floatingActionButton: currentTab == 3 || currentTab == 4
          ? null
          : FloatingActionButton(
              onPressed: showCreateSheet,
              backgroundColor: primary,
              foregroundColor: Colors.white,
              elevation: 3,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.add, size: 28),
            ),
      bottomNavigationBar: bottomNavigation(),
    );
  }

  // HOME SCREEN

  Widget homeScreen() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'CampusLoop.',
                        style: TextStyle(
                          color: primary,
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Text(
                        'Share more. Waste less.',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: () => setState(() => currentTab = 3),
                    icon: const Icon(
                      Icons.chat_bubble_outline_rounded,
                      color: dark,
                    ),
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(
                      Icons.notifications_none_rounded,
                      color: dark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              searchBar(),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 100),
            children: [
              welcomeCard(),
              const SizedBox(height: 26),
              sectionTitle('Explore categories', 'View all', () {
                setState(() => currentTab = 1);
              }),
              const SizedBox(height: 15),
              categoryGrid(),
              const SizedBox(height: 28),
              sectionTitle('Recently listed', 'Explore', () {
                setState(() => currentTab = 1);
              }),
              const SizedBox(height: 14),
              ...listings.take(4).map((item) => listingCard(item)),
              const SizedBox(height: 15),
              sectionTitle('Looking for something?', 'See requests', () {
                setState(() {
                  currentTab = 1;
                  selectedCategory = 'Requests';
                });
              }),
              const SizedBox(height: 12),
              ...listings
                  .where((item) => item.type == 'Requests')
                  .map((item) => listingCard(item)),
            ],
          ),
        ),
      ],
    );
  }

  Widget searchBar() {
    return TextField(
      controller: searchController,
      onChanged: (_) {
        setState(() {
          currentTab = 1;
        });
      },
      decoration: InputDecoration(
        hintText: 'Find books, gadgets, essentials...',
        hintStyle: const TextStyle(color: muted, fontSize: 12),
        prefixIcon: const Icon(Icons.search, color: primary),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget welcomeCard() {
    return Container(
      padding: const EdgeInsets.all(21),
      decoration: BoxDecoration(
        color: primary,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'THE CAMPUS COMMUNITY',
                  style: TextStyle(
                    color: Color(0xFFDDE9E2),
                    fontSize: 10,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 11),
                const Text(
                  'Have something?\nShare it with someone.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    height: 1.35,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 17),
                GestureDetector(
                  onTap: showCreateSheet,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Text(
                      'Create a listing  +',
                      style: TextStyle(
                        color: primary,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.volunteer_activism_outlined,
            color: Color(0xFFDDE9E2),
            size: 73,
          ),
        ],
      ),
    );
  }

  Widget sectionTitle(String title, String action, VoidCallback onTap) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: dark,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: onTap,
          child: Text(
            action,
            style: const TextStyle(
              color: primary,
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
        ),
      ],
    );
  }

  Widget categoryGrid() {
    final data = [
      ('Lend', Icons.handshake_outlined, const Color(0xFFE9F0EB)),
      ('Borrow', Icons.shopping_bag_outlined, const Color(0xFFE8EDF2)),
      ('Free', Icons.card_giftcard_outlined, const Color(0xFFF2EADF)),
      ('Share', Icons.share_outlined, const Color(0xFFEDE8F2)),
      ('Rent', Icons.currency_rupee, const Color(0xFFF2EAE5)),
      ('Requests', Icons.campaign_outlined, const Color(0xFFE8EDF0)),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: data.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 13,
        crossAxisSpacing: 13,
        childAspectRatio: 1.15,
      ),
      itemBuilder: (context, index) {
        final item = data[index];

        return GestureDetector(
          onTap: () {
            setState(() {
              selectedCategory = item.$1;
              currentTab = 1;
            });
          },
          child: Container(
            decoration: BoxDecoration(
              color: item.$3,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(item.$2, color: primary, size: 27),
                const SizedBox(height: 9),
                Text(
                  item.$1,
                  style: const TextStyle(
                    color: dark,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // LISTING CARD

  Color typeColor(String type) {
    switch (type) {
      case 'Lend':
        return const Color(0xFFE4EFE8);
      case 'Borrow':
        return const Color(0xFFE6EDF4);
      case 'Free':
        return const Color(0xFFF3EADB);
      case 'Share':
        return const Color(0xFFECE6F2);
      case 'Rent':
        return const Color(0xFFF3E8E0);
      default:
        return const Color(0xFFE6EDF0);
    }
  }

  
Widget listingCard(Listing item) {
  return GestureDetector(
    onTap: () => showListingDetails(item),
    child: Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFF0F0EB)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 103,
            width: 95,
            decoration: BoxDecoration(
              color: item.color,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(item.icon, color: primary, size: 39),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: typeColor(item.type),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          item.type,
                          style: const TextStyle(
                            color: primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () {
                        setState(() => item.saved = !item.saved);
                      },
                      child: Icon(
                        item.saved
                            ? Icons.favorite
                            : Icons.favorite_border,
                        color: item.saved ? Colors.redAccent : muted,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: dark,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  item.category,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 10,
                  ),
                ),

                // AVAILABILITY STATUS
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.circle,
                      size: 7,
                      color: item.isAvailable
                          ? Colors.green
                          : Colors.redAccent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      item.isAvailable
                          ? 'Available'
                          : 'Unavailable',
                      style: TextStyle(
                        color: item.isAvailable
                            ? Colors.green
                            : Colors.redAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 9),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.price,
                        style: const TextStyle(
                          color: primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: primary,
                      size: 17,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

  // EXPLORE

  Widget exploreScreen() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 25, 22, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Explore',
                style: TextStyle(
                  color: dark,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Find something useful around campus.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
              const SizedBox(height: 18),
              searchBar(),
            ],
          ),
        ),
        SizedBox(
          height: 43,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            children: categories.map((category) {
              final selected = selectedCategory == category;

              return GestureDetector(
                onTap: () {
                  setState(() => selectedCategory = category);
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 9),
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: selected ? primary : Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: selected ? primary : const Color(0xFFEAECE7),
                    ),
                  ),
                  child: Text(
                    category,
                    style: TextStyle(
                      color: selected ? Colors.white : dark,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 17, 22, 100),
            children: [
              Text(
                '${filteredListings.length} listings found',
                style: const TextStyle(color: muted, fontSize: 12),
              ),
              const SizedBox(height: 13),
              ...buildListingList(),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> buildListingList() {
    if (filteredListings.isEmpty) {
      return [
        const Padding(
          padding: EdgeInsets.all(40),
          child: Column(
            children: [
              Icon(Icons.search_off, size: 45, color: muted),
              SizedBox(height: 12),
              Text(
                'No listings found',
                style: TextStyle(color: dark, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 5),
              Text(
                'Try another category or search.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ];
    }

    return filteredListings.map(listingCard).toList();
  }

  // SAVED

  Widget savedScreen() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 27, 22, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saved items',
                style: TextStyle(
                  color: dark,
                  fontSize: 27,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 5),
              Text(
                'Your favourite campus listings.',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            children: buildListingList(),
          ),
        ),
      ],
    );
  }

  // INBOX

  Widget inboxScreen() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Inbox',
            style: TextStyle(
              color: dark,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Connect with students about their listings.',
            style: TextStyle(color: muted, fontSize: 12),
          ),
          const SizedBox(height: 24),

          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: ChatService().getMyChats(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text(
                      'Unable to load conversations.',
                      style: TextStyle(color: muted),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: primary),
                  );
                }

                final chats = snapshot.data?.docs ?? [];

                if (chats.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          color: primary,
                          size: 65,
                        ),
                        SizedBox(height: 15),
                        Text(
                          'No conversations yet',
                          style: TextStyle(
                            color: dark,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        SizedBox(height: 7),
                        Text(
                          'Your conversations will appear here.',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  );
                }

                // Sort conversations by latest activity.
                chats.sort((a, b) {
                  final aTime = a.data()['updatedAt'] as Timestamp?;
                  final bTime = b.data()['updatedAt'] as Timestamp?;

                  return (bTime?.millisecondsSinceEpoch ?? 0).compareTo(
                    aTime?.millisecondsSinceEpoch ?? 0,
                  );
                });

                final currentUserId = FirebaseAuth.instance.currentUser!.uid;

                return ListView.separated(
                  itemCount: chats.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final chat = chats[index];
                    final data = chat.data();

                    final participants = List<String>.from(
                      data['participants'] ?? [],
                    );

                    final otherUserId = participants
                        .where((id) => id != currentUserId)
                        .firstOrNull;

                    final names = Map<String, dynamic>.from(
                      data['participantNames'] ?? {},
                    );

                    final otherUserName = names[otherUserId] ?? 'Student';

                    final listingTitle =
                        data['listingTitle'] ?? 'CampusLoop listing';

                    final lastMessage =
                        data['lastMessage'] ?? 'Start a conversation';

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 8,
                        horizontal: 4,
                      ),
                      leading: CircleAvatar(
                        radius: 25,
                        backgroundColor: softGreen,
                        child: Text(
                          otherUserName.isNotEmpty
                              ? otherUserName[0].toUpperCase()
                              : 'S',
                          style: const TextStyle(
                            color: primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(
                        otherUserName,
                        style: const TextStyle(
                          color: dark,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            listingTitle,
                            style: const TextStyle(
                              color: primary,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: muted, fontSize: 12),
                          ),
                        ],
                      ),
                      trailing: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 15,
                        color: muted,
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                              chatId: chat.id,
                              otherUserName: otherUserName,
                              listingTitle: listingTitle,
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> editMyListing(Listing item) async {
    final titleController = TextEditingController(text: item.title);
    final descriptionController = TextEditingController(text: item.description);
    final priceController = TextEditingController(text: item.price);
    final durationController = TextEditingController(text: item.duration);

    String selectedCategory = item.category;
    bool isSaving = false;

    final categories = [
      'Electronics',
      'Books',
      'Study Materials',
      'Accessories',
      'Clothing',
      'Other',
    ];

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, updateDialog) {
            return AlertDialog(
              backgroundColor: background,
              title: const Text(
                'Edit listing',
                style: TextStyle(color: dark, fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: sheetInput('Item title'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descriptionController,
                      maxLines: 3,
                      decoration: sheetInput('Description'),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedCategory,
                      decoration: sheetInput('Category'),
                      items: categories.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          updateDialog(() {
                            selectedCategory = value;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: priceController,
                      decoration: sheetInput('Price'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: durationController,
                      decoration: sheetInput('Duration'),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel', style: TextStyle(color: muted)),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (titleController.text.trim().isEmpty ||
                              descriptionController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Title and description are required.',
                                ),
                              ),
                            );
                            return;
                          }

                          updateDialog(() => isSaving = true);

                          try {
                            await ListingService().updateListing(
                              listingId: item.listingId!,
                              title: titleController.text,
                              description: descriptionController.text,
                              category: selectedCategory,
                              type: item.type,
                              price: priceController.text,
                              duration: durationController.text,
                            );

                            if (!mounted) return;

                            Navigator.pop(dialogContext);

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              const SnackBar(
                                content: Text('Listing updated successfully!'),
                                backgroundColor: primary,
                              ),
                            );
                          } catch (e) {
                            updateDialog(() => isSaving = false);

                            ScaffoldMessenger.of(this.context).showSnackBar(
                              SnackBar(
                                content: Text('Could not update listing: $e'),
                              ),
                            );
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                  ),
                  child: isSaving
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save changes'),
                ),
              ],
            );
          },
        );
      },
    );

    titleController.dispose();
    descriptionController.dispose();
    priceController.dispose();
    durationController.dispose();
  }

  Future<void> deleteMyListing(Listing item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: background,
        title: const Text('Delete listing?', style: TextStyle(color: dark)),
        content: Text(
          'Are you sure you want to delete "${item.title}"?',
          style: const TextStyle(color: muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || item.listingId == null) return;

    try {
      await ListingService().deleteListing(item.listingId!);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Listing deleted successfully!'),
          backgroundColor: primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not delete listing: $e')));
    }
  }

  Widget myListingsScreen() {
  final user = FirebaseAuth.instance.currentUser;

  if (user == null) {
    return const Scaffold(
      body: Center(child: Text('Please log in first.')),
    );
  }

  return Scaffold(
    backgroundColor: background,
    appBar: AppBar(
      backgroundColor: background,
      elevation: 0,
      title: const Text(
        'My Listings',
        style: TextStyle(color: dark, fontWeight: FontWeight.bold),
      ),
    ),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('listings')
          .where('ownerId', isEqualTo: user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: primary),
          );
        }

        if (snapshot.hasError) {
          return const Center(
            child: Text('Unable to load your listings.'),
          );
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.inventory_2_outlined, size: 55, color: primary),
                SizedBox(height: 14),
                Text(
                  'No listings yet',
                  style: TextStyle(
                    color: dark,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                SizedBox(height: 7),
                Text(
                  'Your published listings will appear here.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ],
            ),
          );
        }

        final myItems = docs.map((doc) {
          final data = doc.data();
          final category = data['category'] ?? 'Other';

          IconData itemIcon;

          switch (category) {
            case 'Books':
              itemIcon = Icons.menu_book_outlined;
              break;
            case 'Electronics':
              itemIcon = Icons.devices_outlined;
              break;
            case 'Accessories':
              itemIcon = Icons.shopping_bag_outlined;
              break;
            case 'Study Materials':
              itemIcon = Icons.description_outlined;
              break;
            default:
              itemIcon = Icons.inventory_2_outlined;
          }

          return Listing(
            isAvailable: data['isAvailable'] ?? true,
            listingId: doc.id,
            ownerId: user.uid,
            title: data['title'] ?? 'Untitled',
            description: data['description'] ?? '',
            type: data['type'] ?? 'Lend',
            category: category,
            owner: data['ownerName'] ?? 'You',
            price: data['price'] ?? 'Negotiable',
            duration: data['duration'] ?? 'Flexible',
            icon: itemIcon,
            color: softGreen,
          );
        }).toList();

        return ListView.builder(
          padding: const EdgeInsets.all(20),
          itemCount: myItems.length,
          itemBuilder: (context, index) {
            final item = myItems[index];

            return Column(
              children: [
                listingCard(item),

                // AVAILABILITY SWITCH
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.isAvailable
                                  ? 'Available'
                                  : 'Currently unavailable',
                              style: const TextStyle(
                                color: dark,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 3),
                            const Text(
                              'Control whether students can contact you',
                              style: TextStyle(
                                color: muted,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: item.isAvailable,
                        activeThumbColor: primary,
                        onChanged: (value) async {
                          try {
                            await ListingService().updateAvailability(
                              listingId: item.listingId!,
                              isAvailable: value,
                            );

                            if (!mounted) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  value
                                      ? 'Your listing is now available.'
                                      : 'Your listing is now unavailable.',
                                ),
                                backgroundColor: primary,
                              ),
                            );
                          } catch (e) {
                            if (!mounted) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Could not update availability: $e',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),

                // EDIT AND DELETE BUTTONS
                Padding(
                  padding: const EdgeInsets.only(bottom: 15),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => editMyListing(item),
                          icon: const Icon(
                            Icons.edit_outlined,
                            size: 17,
                          ),
                          label: const Text('Edit'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primary,
                            side: const BorderSide(color: primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => deleteMyListing(item),
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 17,
                          ),
                          label: const Text('Delete'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(
                              color: Colors.redAccent,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    ),
  );
}
  // PROFILE

  Widget profileScreen() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('Please log in to view your profile.'));
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: primary));
        }

        if (snapshot.hasError) {
          return const Center(child: Text('Unable to load your profile.'));
        }

        final profile = snapshot.data?.data() ?? {};

        final profileName = profile['name'] as String?;
        final name = profileName?.trim().isNotEmpty == true
            ? profileName!.trim()
            : user.displayName ?? 'Campus Member';

        final email = profile['email'] as String? ?? user.email ?? '';

        final currentUserId = FirebaseAuth.instance.currentUser?.uid;

        final myListings = listings
            .where((item) => item.ownerId == currentUserId)
            .length;

        final savedItems = listings.where((item) => item.saved).length;

        return ListView(
          padding: const EdgeInsets.all(23),
          children: [
            const SizedBox(height: 8),
            const Text(
              'My Profile',
              style: TextStyle(
                color: dark,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 30),
            const Center(
              child: CircleAvatar(
                radius: 43,
                backgroundColor: softGreen,
                child: Icon(Icons.person_outline, color: primary, size: 43),
              ),
            ),
            const SizedBox(height: 15),
            Center(
              child: Text(
                name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: dark,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                email,
                textAlign: TextAlign.center,
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Woxsen Student',
                style: TextStyle(
                  color: primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 30),
            Row(
              children: [
                profileStat(myListings.toString(), 'My listings'),
                profileStat(savedItems.toString(), 'Saved'),
              ],
            ),
            const SizedBox(height: 25),
            profileOption(Icons.inventory_2_outlined, 'My listings', () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => myListingsScreen()),
              );
            }),
            profileOption(
              Icons.favorite_border,
              'Saved items',
              () => setState(() => currentTab = 2),
            ),
            profileOption(Icons.payments_outlined, 'Payments', () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PaymentsScreen()),
              );
            }),
            profileOption(Icons.shopping_bag_outlined, 'My borrowed items'),
            profileOption(Icons.handshake_outlined, 'My lent items'),
            profileOption(Icons.settings_outlined, 'Settings'),
            profileOption(Icons.help_outline, 'Help & support'),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final confirm = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      backgroundColor: background,
                      title: const Text(
                        'Log out?',
                        style: TextStyle(color: dark),
                      ),
                      content: const Text(
                        'Are you sure you want to log out of CampusLoop?',
                        style: TextStyle(color: muted),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () {
                            Navigator.pop(dialogContext, false);
                          },
                          child: const Text(
                            'Cancel',
                            style: TextStyle(color: muted),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(dialogContext, true);
                          },
                          child: const Text(
                            'Log out',
                            style: TextStyle(color: Colors.redAccent),
                          ),
                        ),
                      ],
                    ),
                  );

                  if (confirm == true) {
                    await FirebaseAuth.instance.signOut();
                  }
                },
                icon: const Icon(Icons.logout, color: Colors.redAccent),
                label: const Text(
                  'Log out',
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xFFE8E8E3)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 25),
          ],
        );
      },
    );
  }

  Widget profileStat(String value, String label) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: primary,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(label, style: const TextStyle(color: muted, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  Widget profileOption(IconData icon, String title, [VoidCallback? onTap]) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: softGreen,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: primary),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: dark,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
      trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: muted),
    );
  }

  // BOTTOM NAVIGATION

  Widget bottomNavigation() {
    final icons = [
      Icons.home_rounded,
      Icons.explore_outlined,
      Icons.favorite_border,
      Icons.chat_bubble_outline,
      Icons.person_outline,
    ];

    final labels = ['Home', 'Explore', 'Saved', 'Inbox', 'Profile'];

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(5, (index) {
              final selected = currentTab == index;

              return GestureDetector(
                onTap: () {
                  setState(() => currentTab = index);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? softGreen : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        icons[index],
                        color: selected ? primary : muted,
                        size: 22,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        labels[index],
                        style: TextStyle(
                          fontSize: 9,
                          color: selected ? primary : muted,
                          fontWeight: selected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // LISTING DETAILS

  void showListingDetails(Listing item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: background,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    height: 5,
                    width: 40,
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  height: 170,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: item.color,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(item.icon, size: 65, color: primary),
                ),
                const SizedBox(height: 17),
                Text(
                  item.type.toUpperCase(),
                  style: const TextStyle(
                    color: primary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  item.title,
                  style: const TextStyle(
                    color: dark,
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  item.description,
                  style: const TextStyle(
                    color: muted,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                detailRow(Icons.person_outline, 'Listed by', item.owner),
                detailRow(Icons.category_outlined, 'Category', item.category),
                detailRow(Icons.payments_outlined, 'Price', item.price),
                detailRow(Icons.schedule, 'Duration', item.duration),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () async {
                      final currentUser = FirebaseAuth.instance.currentUser;

                      if (currentUser == null) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          const SnackBar(content: Text('Please log in first.')),
                        );
                        return;
                      }

                      if (item.listingId == null || item.ownerId == null) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Messaging is available for Firebase student listings only.',
                            ),
                          ),
                        );
                        return;
                      }

                      if (item.ownerId == currentUser.uid) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          const SnackBar(
                            content: Text('This is your own listing.'),
                          ),
                        );
                        return;
                      }

                      final navigator = Navigator.of(sheetContext);
                      final messenger = ScaffoldMessenger.of(sheetContext);

                      try {
                        final chatId = await ChatService().startOrGetChat(
                          otherUserId: item.ownerId!,
                          otherUserName: item.owner,
                          listingId: item.listingId!,
                          listingTitle: item.title,
                        );

                        if (!mounted) return;

                        navigator.pop();

                        await Navigator.of(this.context).push(
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                              chatId: chatId,
                              otherUserName: item.owner,
                              listingTitle: item.title,
                            ),
                          ),
                        );
                      } catch (e) {
                        if (!mounted) return;

                        messenger.showSnackBar(
                          SnackBar(content: Text('Could not open chat: $e')),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      item.type == 'Requests'
                          ? 'Respond to request'
                          : 'Contact student',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: primary),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(color: muted, fontSize: 12)),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              color: dark,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // CREATE LISTING

  void showCreateSheet() {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final priceController = TextEditingController();
    final durationController = TextEditingController(text: '3 days');

    String selectedType = 'Lend';
    String selectedItemCategory = 'Electronics';
    bool isPublishing = false;

    final types = ['Lend', 'Borrow', 'Free', 'Share', 'Rent', 'Requests'];

    final itemCategories = [
      'Electronics',
      'Books',
      'Study Materials',
      'Accessories',
      'Clothing',
      'Other',
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, updateSheet) {
            return Padding(
              padding: EdgeInsets.only(
                left: 22,
                right: 22,
                top: 25,
                bottom: MediaQuery.of(context).viewInsets.bottom + 25,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Create a listing',
                      style: TextStyle(
                        color: dark,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'What would you like to share with your campus?',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'What do you want to do?',
                      style: TextStyle(
                        color: dark,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: types.map((type) {
                        final selected = selectedType == type;

                        return GestureDetector(
                          onTap: isPublishing
                              ? null
                              : () {
                                  updateSheet(() => selectedType = type);
                                },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 13,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: selected ? primary : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              type,
                              style: TextStyle(
                                color: selected ? Colors.white : dark,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 19),
                    TextField(
                      controller: titleController,
                      enabled: !isPublishing,
                      decoration: sheetInput('Item name / Request title'),
                    ),
                    const SizedBox(height: 13),
                    TextField(
                      controller: descriptionController,
                      enabled: !isPublishing,
                      maxLines: 3,
                      decoration: sheetInput('Describe your item or request'),
                    ),
                    const SizedBox(height: 13),
                    DropdownButtonFormField<String>(
                      value: selectedItemCategory,
                      decoration: sheetInput('Category'),
                      items: itemCategories.map((category) {
                        return DropdownMenuItem(
                          value: category,
                          child: Text(category),
                        );
                      }).toList(),
                      onChanged: isPublishing
                          ? null
                          : (value) {
                              if (value != null) {
                                updateSheet(() => selectedItemCategory = value);
                              }
                            },
                    ),
                    if (selectedType == 'Rent' ||
                        selectedType == 'Lend' ||
                        selectedType == 'Borrow') ...[
                      const SizedBox(height: 13),
                      TextField(
                        controller: priceController,
                        enabled: !isPublishing,
                        keyboardType: TextInputType.text,
                        decoration: sheetInput(
                          selectedType == 'Rent'
                              ? 'Rental price (e.g. ₹50/day)'
                              : 'Price (or enter Free)',
                        ),
                      ),
                    ],
                    if (selectedType != 'Free' &&
                        selectedType != 'Share' &&
                        selectedType != 'Requests') ...[
                      const SizedBox(height: 13),
                      TextField(
                        controller: durationController,
                        enabled: !isPublishing,
                        decoration: sheetInput('Available duration'),
                      ),
                    ],
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: isPublishing
                            ? null
                            : () async {
                                if (titleController.text.trim().isEmpty ||
                                    descriptionController.text.trim().isEmpty) {
                                  ScaffoldMessenger.of(
                                    this.context,
                                  ).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Please complete the required fields.',
                                      ),
                                    ),
                                  );
                                  return;
                                }

                                if (selectedType == 'Rent' &&
                                    priceController.text.trim().isEmpty) {
                                  ScaffoldMessenger.of(this.context)
                                      .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Please enter the rental price.',
                                          ),
                                        ),
                                      );
                                  return;
                                }

                                updateSheet(() {
                                  isPublishing = true;
                                });

                                try {
                                  await createListing(
                                    titleController.text.trim(),
                                    descriptionController.text.trim(),
                                    selectedType,
                                    selectedItemCategory,
                                    priceController.text.trim(),
                                    durationController.text.trim(),
                                  );

                                  if (!mounted) return;

                                  Navigator.pop(sheetContext);

                                  ScaffoldMessenger.of(this.context)
                                      .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Your listing has been published!',
                                          ),
                                          backgroundColor: primary,
                                        ),
                                      );
                                } catch (e) {
                                  updateSheet(() {
                                    isPublishing = false;
                                  });

                                  ScaffoldMessenger.of(this.context)
                                      .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Could not publish listing: $e',
                                          ),
                                        ),
                                      );
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: primary,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: primary.withOpacity(0.6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: isPublishing
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                'Publish listing',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      titleController.dispose();
      descriptionController.dispose();
      priceController.dispose();
      durationController.dispose();
    });
  }

  InputDecoration sheetInput(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: muted),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide.none,
      ),
    );
  }
}
