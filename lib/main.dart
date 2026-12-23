import 'features/auth/email_otp_screen.dart';
import 'core/widgets/lazy_indexed_stack.dart';
import 'core/firebase_bootstrap.dart';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'features/traveler/public_provider_repository.dart';
import 'features/bookings/firestore_agency_booking_repository.dart';
import 'features/travel_agency/travel_agency_firestore_repository.dart';

import 'dart:async';

import 'core/platform/photo_bytes.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart' show rootBundle;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'core/theme/safar_theme.dart';
import 'features/bookings/booking_model.dart';
import 'features/bookings/firestore_stay_booking_repository.dart';
import 'features/bookings/firestore_rental_booking_repository.dart';
import 'features/guest_house_owner/owner_demo_data.dart';
import 'core/config/safar_build.dart';
import 'features/guest_house_owner/owner_property.dart';
import 'features/guest_house_owner/guest_house_room_repository.dart';
import 'features/guest_house_owner/guest_house_directory_repository.dart';
import 'features/guest_house_owner/guest_house_management_repository.dart';
import 'features/guest_house_owner/guest_house_review_repository.dart';
import 'features/guest_house_owner/owner_shell.dart';
import 'features/onboarding/safar_welcome.dart';
import 'features/rental_company/rental_company_repository.dart';
import 'features/rental_company/rental_company_firestore_repository.dart';
import 'features/rental_company/rental_company_models.dart';
import 'features/rental_company/rental_company_shell.dart';
import 'features/rental_company/rental_company_auth.dart';
import 'features/traveler/traveler_home.dart';
import 'features/travel_agency/travel_agency_repository.dart';
import 'features/travel_agency/travel_agency_auth.dart';
import 'features/auth/safar_auth_service.dart';
import 'features/auth/registration_cover_uploader.dart';
import 'features/auth/safar_user_profile.dart';
import 'features/auth/safar_user_role.dart';
import 'features/auth/user_profile_repository.dart';
import 'features/auth/firebase_image_storage.dart';
import 'features/travel_agency/travel_agency_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Inter',
    ], await rootBundle.loadString('assets/fonts/Inter-OFL.txt'));
  });
  runApp(FirebaseBootstrap(appBuilder: (_) => const SafarApp()));
}

enum _DemoRole { traveler, owner, rentalCompany, travelAgency }

class SafarApp extends StatefulWidget {
  const SafarApp({super.key});

  @override
  State<SafarApp> createState() => _SafarAppState();
}

class _SafarAppState extends State<SafarApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  ThemeMode _appearance = ThemeMode.system;
  bool _demoSession = false;
  _DemoRole _role = _DemoRole.traveler;
  String _travelerName = '';
  SafarAuthService? _authInstance;
  UserProfileRepository? _profilesInstance;
  GuestHouseRoomRepository? _guestHouseRoomsInstance;
  GuestHouseDirectoryRepository? _guestHouseDirectoryInstance;
  GuestHouseReviewRepository? _guestHouseReviewsInstance;
  FirestoreStayBookingRepository? _stayBookingsInstance;
  SafarAuthService get _auth => _authInstance ??= SafarAuthService(
    onEmailVerificationRequired: _verifyRegistrationEmail,
    requireVerifiedEmail: safarEmailOtpEnabled,
  );
  UserProfileRepository get _profiles =>
      _profilesInstance ??= UserProfileRepository();
  GuestHouseRoomRepository get _guestHouseRooms =>
      _guestHouseRoomsInstance ??= GuestHouseRoomRepository();
  GuestHouseDirectoryRepository get _guestHouseDirectory =>
      _guestHouseDirectoryInstance ??= GuestHouseDirectoryRepository(
        rooms: _guestHouseRooms,
      );
  GuestHouseReviewRepository get _guestHouseReviews =>
      _guestHouseReviewsInstance ??= GuestHouseReviewRepository();
  FirestoreStayBookingRepository get _stayBookings =>
      _stayBookingsInstance ??= FirestoreStayBookingRepository();
  bool _authFlowInProgress = false;
  String? _profileUid;
  String? _travelerUid;
  Future<SafarUserProfile?>? _profileFuture;
  final _demoProperty = DemoProperty(
    today: DateUtils.dateOnly(DateTime.now()),
    seedReceptionists: true,
  );
  DemoProperty? _registeredProperty;
  List<DemoProperty> _travelerGuestHouses = [];
  bool _loadingStays = false;
  bool _stayLoadFailed = false;
  int _catalogLoad = 0;
  StreamSubscription<List<DemoBooking>>? _stayBookingsSubscription;
  StreamSubscription<List<GuestHouseReview>>? _reviewsSubscription;
  StreamSubscription<List<RentalBooking>>? _rentalBookingsSubscription;
  StreamSubscription<List<RentalVehicle>>? _rentalFleetSubscription;
  StreamSubscription<List<DemoBooking>>? _travelerRentalSubscription;
  FirestoreRentalBookingRepository? _rentalBookingStore;
  FirestoreRentalBookingRepository get _rentalBookings =>
      _rentalBookingStore ??= FirestoreRentalBookingRepository();
  DemoProperty get _property => _registeredProperty ?? _demoProperty;
  late DemoBookingRepository _bookings = DemoBookingRepository(
    ownerSamples: _property.seedBookings(),
  );
  final _rentalCompany = RentalCompanyRepository();
  final _travelAgency = TravelAgencyRepository();
  StreamSubscription? _publicProviderSubscription;
  FirestoreAgencyBookingRepository? _agencyBookingStore;
  FirestoreAgencyBookingRepository get _agencyBookings =>
      _agencyBookingStore ??= FirestoreAgencyBookingRepository();
  StreamSubscription<List<DemoBooking>>? _travelerAgencySubscription;

  void _switchRole(_DemoRole role) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _role = role);
  }

  void _changeAppearance(ThemeMode mode) => setState(() => _appearance = mode);

  void _enter(SafarRole role, String? name) {
    if (!safarDemoEnabled) return;
    setState(() {
      _demoSession = true;
      _role = switch (role) {
        SafarRole.guestHouse => _DemoRole.owner,
        SafarRole.carRent => _DemoRole.rentalCompany,
        SafarRole.travelAgency => _DemoRole.travelAgency,
        SafarRole.traveler => _DemoRole.traveler,
      };
      _travelerName = name ?? '';
    });
  }

  SafarUserRole _userRole(SafarRole role) => switch (role) {
    SafarRole.traveler => SafarUserRole.traveler,
    SafarRole.guestHouse => SafarUserRole.guestHouse,
    SafarRole.carRent => SafarUserRole.carRental,
    SafarRole.travelAgency => SafarUserRole.travelAgency,
  };

  Future<void> _verifyRegistrationEmail(User user) async {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) throw const EmailVerificationRequiredException();
    final verified = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (routeContext) => EmailOtpScreen(
          onVerified: () => Navigator.of(routeContext).pop(true),
          onCancel: () async {
            await _auth.signOut();
            if (routeContext.mounted) Navigator.of(routeContext).pop(false);
          },
        ),
      ),
    );
    if (verified != true) throw const EmailVerificationCancelledException();
  }

  Future<String?> _login({
    required SafarRole role,
    required String email,
    required String password,
  }) async {
    try {
      setState(() => _authFlowInProgress = true);
      await _auth.signIn(
        email: email,
        password: password,
        selectedRole: _userRole(role),
      );
      _profileUid = null;
      return null;
    } catch (error) {
      return _authMessage(error);
    } finally {
      if (mounted) setState(() => _authFlowInProgress = false);
    }
  }

  Future<String?> _registerTraveler({
    required String email,
    required String password,
    required String displayName,
    required String phone,
  }) async {
    try {
      setState(() => _authFlowInProgress = true);
      await _auth.register(
        email: email,
        password: password,
        role: SafarUserRole.traveler,
        displayName: displayName,
        phone: phone,
      );
      _travelerName = displayName;
      _profileUid = null;
      return null;
    } catch (error) {
      return _authMessage(error);
    } finally {
      if (mounted) setState(() => _authFlowInProgress = false);
    }
  }

  Future<String?> _googleTraveler() async {
    try {
      setState(() => _authFlowInProgress = true);
      final (_, profile) = await _auth.signInGoogleTraveler();
      _travelerName = profile.displayName;
      _profileUid = null;
      return null;
    } catch (error) {
      if (error is GoogleSignInException) {
        debugPrint('Safar Google sign-in: ${error.code.name}');
      } else if (error is FirebaseException) {
        debugPrint('Safar Google sign-in: ${error.plugin}/${error.code}');
      }
      return _authMessage(error);
    } finally {
      if (mounted) setState(() => _authFlowInProgress = false);
    }
  }

  Future<String?> _appleTraveler() async {
    try {
      setState(() => _authFlowInProgress = true);
      final (_, profile) = await _auth.signInAppleTraveler();
      _travelerName = profile.displayName;
      _profileUid = null;
      return null;
    } catch (error) {
      return _authMessage(error);
    } finally {
      if (mounted) setState(() => _authFlowInProgress = false);
    }
  }

  Future<String?> _passwordReset(String email) async {
    try {
      await _auth.sendPasswordReset(email);
      return null;
    } on FirebaseAuthException catch (error) {
      // Avoid disclosing which addresses are registered with Safar.
      if (error.code == 'user-not-found') return null;
      return _authMessage(error);
    } catch (error) {
      return _authMessage(error);
    }
  }

  Future<SafarUserProfile?> _loadSessionProfile(String uid) async {
    await _publicProviderSubscription?.cancel();
    _publicProviderSubscription = null;
    await _travelerRentalSubscription?.cancel();
    _travelerRentalSubscription = null;
    await _rentalBookingsSubscription?.cancel();
    _rentalBookingsSubscription = null;
    await _rentalFleetSubscription?.cancel();
    _rentalFleetSubscription = null;
    await _travelerAgencySubscription?.cancel();
    _travelerAgencySubscription = null;
    await _travelAgency.detach();
    _travelerUid = null;
    var loadedProfile = await _profiles
        .load(uid)
        .timeout(const Duration(seconds: 12));
    final account = _auth.currentUser;
    if (loadedProfile != null &&
        account?.uid == uid &&
        account?.email != null &&
        account!.email != loadedProfile.email) {
      await account.getIdToken(true);
      await _profiles.syncVerifiedEmail(uid, account.email!);
      loadedProfile = await _profiles.load(uid);
    }
    final profile = loadedProfile;
    if (profile == null || !profile.isComplete) return profile;
    if (profile.role == SafarUserRole.traveler) {
      _travelerName = profile.displayName;
      _travelerUid = uid;
      for (final property in _travelerGuestHouses) {
        property.dispose();
      }
      _travelerGuestHouses = [];
      _loadingStays = true;
      _stayLoadFailed = false;
      unawaited(_refreshTravelerCatalog(uid));
      await _watchStayBookings(uid, owner: false);
      _travelerRentalSubscription = _rentalBookings
          .watchTraveler(uid)
          .listen(
            (records) => _bookings.replaceRemoteBookings(
              records,
              kind: ReservationKind.car,
            ),
            onError: (Object error) =>
                debugPrint('Vehicle bookings could not be loaded: $error'),
          );
      _travelerAgencySubscription = _agencyBookings
          .watchTraveler(uid)
          .listen(
            (records) => _bookings.replaceRemoteBookings(
              records,
              kind: ReservationKind.tour,
            ),
            onError: (Object e) =>
                debugPrint('Agency bookings could not be loaded: $e'),
          );
      _bookings.persistStayReview = (booking, stars, comment) async {
        final ownerUid = booking.details?.propertyId;
        if (ownerUid == null) return false;
        try {
          await _guestHouseReviews.submit(
            ownerUid: ownerUid,
            bookingId: booking.reference,
            travelerUid: uid,
            stars: stars,
            comment: comment,
          );
          return true;
        } catch (_) {
          return false;
        }
      };
      _bookings.persistTravelerStatus = (booking, status) async {
        if (!booking.needsOwnerApproval || !booking.remote) return true;
        if (booking.details?.service.kind == ReservationKind.car) {
          return status == DemoBookingStatus.cancelled &&
              await _rentalBookings.cancel(booking);
        }
        if (booking.details?.service.kind == ReservationKind.tour) {
          return status == DemoBookingStatus.cancelled &&
              await _agencyBookings.cancel(booking);
        }
        return _stayBookings.updateTravelerStatus(booking, status);
      };
      _bookings.persistStayApproval = null;
      _bookings.persistStayRejection = null;
      _bookings.persistStayCheckIn = null;
      _bookings.persistStayCheckOut = null;
      _bookings.persistStayReviewResponse = null;
      _bookings.persistStayReviewReport = null;
      return profile;
    }
    if (!profile.role.isBusiness) return profile;
    final business = await _profiles
        .loadBusiness(uid)
        .timeout(const Duration(seconds: 12));
    if (business == null) return profile;
    _publicProviderSubscription = FirebaseFirestore.instance
        .collection('businessProfiles')
        .doc(uid)
        .snapshots()
        .listen((snapshot) {
          final data = snapshot.data();
          if (data != null)
            unawaited(
              PublicProviderRepository.refreshPublished(uid, data).catchError(
                (Object error) => debugPrint(
                  'Public provider contact refresh failed: $error',
                ),
              ),
            );
        });
    final areas = (business['operatingAreas'] as List<dynamic>? ?? const [])
        .whereType<String>()
        .toList();
    final remoteCover = business['coverImageRef'] as String?;
    switch (profile.role) {
      case SafarUserRole.guestHouse:
        final property = DemoProperty(
          today: DateUtils.dateOnly(DateTime.now()),
          propertyId: uid,
          persistRoom: (room) => _guestHouseRooms.saveRoom(uid, room),
          persistProfile: (value, ownerName, ownerEmail, totalRooms) async {
            final cover = await FirebaseImageStorage().uploadBusinessImage(
              uid,
              'profile',
              value.cover,
              fileName: 'cover',
            );
            await _profiles.updateBusinessProfile(uid, profile.role, {
              'ownerName': ownerName,
              'ownerEmail': ownerEmail,
              'ownerPhone': value.contact,
              'businessName': value.name,
              'email': value.email,
              'phone': value.contact,
              'address': value.address,
              'description': value.description,
              'amenities': value.amenities,
              'policies': value.policies,
              'totalRooms': totalRooms,
              'coverImageRef': cover,
            });
            return (
              name: value.name,
              description: value.description,
              address: value.address,
              contact: value.contact,
              email: value.email,
              amenities: value.amenities,
              policies: value.policies,
              cover: cover,
            );
          },
        );
        final management = GuestHouseManagementRepository(ownerUid: uid);
        property.managementRepository = management;
        property.reviewRepository = _guestHouseReviews;
        property.saveProfile((
          name: business['businessName'] as String? ?? 'Guest House',
          description: business['description'] as String? ?? '',
          address: business['address'] as String? ?? '',
          contact: business['phone'] as String? ?? '',
          email: business['email'] as String? ?? profile.email,
          amenities: business['amenities'] as String? ?? '',
          policies: business['policies'] as String? ?? '',
          cover: remoteCover ?? 'guest_exterior',
        ), totalRooms: business['totalRooms'] as int?);
        property.restoreOwnerAccount(
          business['ownerName'] as String? ?? profile.displayName,
          business['ownerEmail'] as String? ?? profile.email,
        );
        final managementReady =
            (
                  management.loadSettings(),
                  management.loadMaintenance(),
                  management.loadDeals(),
                  management.loadStaff(),
                  management.loadActivity(),
                ).wait
                .timeout(const Duration(seconds: 15))
                .then<void>((data) {
                  property.restoreManagement(
                    settings: data.$1,
                    maintenance: data.$2,
                    deals: data.$3,
                    staff: data.$4,
                    events: data.$5,
                  );
                })
                .catchError((Object error) {
                  debugPrint(
                    'Guest-house management data could not be loaded: $error',
                  );
                });
        try {
          final loaded = await (
            _guestHouseRooms
                .loadRooms(uid)
                .timeout(const Duration(seconds: 15)),
            managementReady,
          ).wait;
          property.restoreRooms(loaded.$1);
        } catch (_) {
          property.dispose();
          rethrow;
        }
        _registeredProperty?.dispose();
        _registeredProperty = property;
        _bookings.dispose();
        _bookings = DemoBookingRepository(
          ownerSamples: property.seedBookings(),
        );
        await _watchStayBookings(uid, owner: true);
        await _reviewsSubscription?.cancel();
        _reviewsSubscription = _guestHouseReviews.watchOwner(uid).listen((
          reviews,
        ) {
          property.restoreReviewAggregate(reviews);
          for (final review in reviews) {
            unawaited(
              management
                  .createNotification(
                    id: 'review_${review.bookingId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}',
                    title: 'New verified review',
                    detail: 'A traveler reviewed ${property.profile.name}',
                    topic: 'reviews',
                    bookingId: review.bookingId,
                  )
                  .catchError((Object error) {
                    debugPrint(
                      'Review notification could not be saved: $error',
                    );
                  }),
            );
            _bookings.restoreRemoteReview(
              bookingId: review.bookingId,
              stars: review.stars,
              comment: review.comment,
              at: review.createdAt,
              response: review.response,
              reported: review.reported,
            );
          }
        });
        _bookings.persistStayApproval = (booking) => !booking.remote
            ? Future.value(true)
            : _stayBookings.approve(booking);
        _bookings.persistStayPaymentVerification = (booking) async {
          if (!booking.remote) return true;
          final verified = await _stayBookings.verifyPayment(booking);
          if (verified) booking.paymentVerifiedBy = uid;
          return verified;
        };
        _bookings.persistStayReview = null;
        _bookings.persistStayRejection = (booking, reason) => !booking.remote
            ? Future.value(true)
            : _stayBookings.reject(booking, reason);
        _bookings.persistTravelerStatus = (booking, status) =>
            status == DemoBookingStatus.expired && booking.remote
            ? _stayBookings.updateTravelerStatus(booking, status)
            : Future.value(true);
        _bookings.persistStayCheckIn = (booking, at) => !booking.remote
            ? Future.value(true)
            : _stayBookings.checkIn(booking, at);
        _bookings.persistStayCheckOut = (booking, at, charges) =>
            !booking.remote
            ? Future.value(true)
            : _stayBookings.checkOut(booking, at, charges);
        _bookings.persistWalkIn = _stayBookings.createWalkIn;
        _bookings.persistStayExtension = _stayBookings.extendStay;
        _bookings.persistStayReviewResponse = (booking, response) async {
          try {
            await _guestHouseReviews.respond(
              ownerUid: uid,
              bookingId: booking.reference,
              response: response,
            );
            return true;
          } catch (_) {
            return false;
          }
        };
        _bookings.persistStayReviewReport = (booking) async {
          try {
            await _guestHouseReviews.report(
              ownerUid: uid,
              bookingId: booking.reference,
            );
            return true;
          } catch (_) {
            return false;
          }
        };
        break;
      case SafarUserRole.carRental:
        _rentalCompany.registerCompany(
          ownerName: business['ownerName'] as String? ?? profile.displayName,
          ownerEmail: business['ownerEmail'] as String? ?? profile.email,
          ownerPhone: business['ownerPhone'] as String? ?? profile.phone ?? '',
          name: business['businessName'] as String? ?? 'Rental Company',
          phone: business['phone'] as String? ?? '',
          email: business['email'] as String? ?? profile.email,
          address: business['address'] as String? ?? '',
          description: business['description'] as String? ?? '',
          operatingLocations: areas,
          fleetSize: business['fleetSize'] as int? ?? 1,
          coverImage: remoteCover ?? 'intro_cars',
        );
        _rentalCompany.restoreWalkInSettings(
          account: business['walkInAccount'] as String? ?? '',
          qr: business['walkInQr'] as String?,
        );
        final rentalManagement = RentalCompanyFirestoreRepository(
          ownerUid: uid,
        );
        _rentalCompany.attachManagementRepository(rentalManagement);
        try {
          _rentalCompany.restorePersistentData(await rentalManagement.load());
          _rentalFleetSubscription = rentalManagement.watchVehicles().listen(
            _rentalCompany.restoreVehicles,
            onError: (Object error) =>
                debugPrint('Fleet refresh failed: $error'),
          );
          _rentalBookingsSubscription = rentalManagement.watchBookings().listen(
            _rentalCompany.restoreBookings,
            onError: (Object error) => debugPrint(
              'Rental company bookings could not be refreshed: $error',
            ),
          );
        } catch (error) {
          debugPrint('Rental company records could not be loaded: $error');
          _rentalCompany.restorePersistentData(
            const RentalCompanyData(
              vehicles: [],
              bookings: [],
              maintenance: [],
              campaigns: [],
              notifications: [],
              inspections: {},
            ),
          );
        }
        break;
      case SafarUserRole.travelAgency:
        _travelAgency.registerAgency(
          ownerName: business['ownerName'] as String? ?? profile.displayName,
          ownerEmail: business['ownerEmail'] as String? ?? profile.email,
          ownerPhone: business['ownerPhone'] as String? ?? profile.phone ?? '',
          name: business['businessName'] as String? ?? 'Travel Agency',
          phone: business['phone'] as String? ?? '',
          email: business['email'] as String? ?? profile.email,
          address: business['address'] as String? ?? '',
          description: business['description'] as String? ?? '',
          operatingAreas: areas,
          coverImage: remoteCover ?? 'intro_agency',
        );
        await _travelAgency.attach(TravelAgencyFirestoreRepository(uid));
        break;
      case SafarUserRole.traveler:
        break;
    }
    return profile;
  }

  Future<void> _watchStayBookings(String uid, {required bool owner}) async {
    await _stayBookingsSubscription?.cancel();
    _bookings.clearRemoteBookings();
    var firstOwnerSnapshot = true;
    final previousStatuses = <String, DemoBookingStatus>{};
    final stream = owner
        ? _stayBookings.watchOwner(uid)
        : _stayBookings.watchTraveler(uid);
    _stayBookingsSubscription = stream.listen(
      (records) {
        if (owner) {
          final current = {
            for (final booking in records) booking.reference: booking.status,
          };
          {
            for (final booking in records) {
              if (firstOwnerSnapshot &&
                  booking.status != DemoBookingStatus.pending &&
                  booking.status != DemoBookingStatus.awaitingPayment) {
                continue;
              }
              if (previousStatuses[booking.reference] == booking.status)
                continue;
              final (title, topic) = switch (booking.status) {
                DemoBookingStatus.pending => (
                  'New booking request',
                  'bookings',
                ),
                DemoBookingStatus.awaitingPayment => (
                  'Booking approved',
                  'bookings',
                ),
                DemoBookingStatus.confirmed => (
                  'Booking confirmed',
                  'bookings',
                ),
                DemoBookingStatus.rejected => ('Booking rejected', 'bookings'),
                DemoBookingStatus.cancelled => (
                  'Booking cancelled',
                  'bookings',
                ),
                DemoBookingStatus.ongoing => ('Guest checked in', 'reminders'),
                DemoBookingStatus.completed => (
                  'Guest checked out',
                  'reminders',
                ),
                DemoBookingStatus.expired => ('Booking expired', 'bookings'),
              };
              final target = booking.reference.replaceAll(
                RegExp(r'[^A-Za-z0-9_-]'),
                '_',
              );
              unawaited(
                GuestHouseManagementRepository(ownerUid: uid)
                    .createNotification(
                      id: 'booking_${target}_${booking.status.name}',
                      title: title,
                      detail:
                          '${booking.details?.traveler ?? 'Guest'} · ${booking.reference}',
                      topic: topic,
                      bookingId: booking.reference,
                    )
                    .catchError((Object error) {
                      debugPrint(
                        'Booking notification could not be saved: $error',
                      );
                    }),
              );
            }
          }
          firstOwnerSnapshot = false;
          previousStatuses
            ..clear()
            ..addAll(current);
        }
        _bookings.replaceRemoteBookings(records, kind: ReservationKind.stay);
        if (!owner) {
          for (final booking in records) {
            if (booking.status == DemoBookingStatus.completed) {
              unawaited(_loadTravelerReview(uid, booking));
            }
          }
        }
      },
      onError: (_) {
        // The dashboards retain local/demo data if Firestore is unavailable.
      },
    );
  }

  Future<void> _refreshTravelerCatalog(String uid) async {
    final generation = ++_catalogLoad;
    try {
      final properties = await _guestHouseDirectory.loadPublished();
      if (!mounted || _travelerUid != uid || generation != _catalogLoad) {
        for (final property in properties) {
          property.dispose();
        }
        return;
      }
      setState(() {
        for (final property in _travelerGuestHouses) {
          property.dispose();
        }
        _travelerGuestHouses = properties;
        _loadingStays = false;
        _stayLoadFailed = false;
      });
    } catch (_) {
      if (mounted && _travelerUid == uid && generation == _catalogLoad) {
        setState(() {
          _loadingStays = false;
          _stayLoadFailed = true;
        });
      }
    }
  }

  Future<void> _loadTravelerReview(String uid, DemoBooking booking) async {
    final ownerUid = booking.details?.propertyId;
    if (ownerUid == null) return;
    try {
      final review = await _guestHouseReviews.loadForBooking(
        ownerUid,
        booking.reference,
      );
      if (!mounted || _travelerUid != uid || review == null) return;
      _bookings.restoreRemoteReview(
        bookingId: review.bookingId,
        stars: review.stars,
        comment: review.comment,
        at: review.createdAt,
        response: review.response,
        reported: review.reported,
      );
    } catch (error) {
      debugPrint('Stay review could not be loaded: $error');
    }
  }

  Future<void> _changeTravelerBookingStatus(
    DemoBooking booking,
    DemoBookingStatus status,
  ) async {
    var updated = false;
    try {
      updated = await _bookings.updateStatusPersisted(booking, status);
    } catch (_) {
      updated = false;
    }
    if (!updated && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The booking update could not be saved. Try again.'),
        ),
      );
    }
  }

  Future<bool> _register(BuildContext context) async {
    final registration = await openGuestHouseRegistration(context);
    if (registration == null) return false;
    final property = registration.property;
    if (Firebase.apps.isEmpty) {
      if (!mounted) {
        property.dispose();
        return false;
      }
      setState(() {
        _registeredProperty?.dispose();
        _registeredProperty = property;
      });
      return true;
    }
    try {
      setState(() => _authFlowInProgress = true);
      await _auth.register(
        email: property.profile.email,
        password: registration.password,
        role: SafarUserRole.guestHouse,
        displayName: registration.ownerName,
        phone: property.profile.contact,
        businessProfile: {
          'ownerName': registration.ownerName,
          'ownerEmail': registration.ownerEmail,
          'ownerPhone': property.profile.contact,
          'businessName': property.profile.name,
          'email': property.profile.email,
          'phone': property.profile.contact,
          'address': property.profile.address,
          'description': property.profile.description,
          'amenities': property.profile.amenities,
          'policies': property.profile.policies,
          'operatingAreas': <String>[],
          'coverImageRef': property.profile.cover,
        },
      );
      await _auth.signOut();
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_authMessage(error))));
      property.dispose();
      return false;
    } finally {
      if (mounted) setState(() => _authFlowInProgress = false);
    }
    if (!mounted) {
      property.dispose();
      return false;
    }
    setState(() {
      _registeredProperty?.dispose();
      _registeredProperty = property;
    });
    return true;
  }

  Future<bool> _registerRentalCompany(BuildContext context) async {
    final registration = await openRentalCompanyRegistration(context);
    if (registration == null) return false;
    if (Firebase.apps.isNotEmpty)
      try {
        setState(() => _authFlowInProgress = true);
        await _auth.register(
          email: registration.email,
          password: registration.password,
          role: SafarUserRole.carRental,
          displayName: registration.ownerName,
          phone: registration.ownerPhone,
          businessProfile: {
            'ownerName': registration.ownerName,
            'ownerEmail': registration.ownerEmail,
            'ownerPhone': registration.ownerPhone,
            'businessName': registration.name,
            'email': registration.email,
            'phone': registration.phone,
            'address': registration.address,
            'description': registration.description,
            'operatingAreas': registration.operatingLocations,
            'fleetSize': registration.fleetSize,
            'coverImageRef': registration.coverImage,
          },
        );
        await _auth.signOut();
      } catch (error) {
        if (mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(_authMessage(error))));
        return false;
      } finally {
        if (mounted) setState(() => _authFlowInProgress = false);
      }
    _rentalCompany.registerCompany(
      ownerName: registration.ownerName,
      ownerEmail: registration.ownerEmail,
      ownerPhone: registration.ownerPhone,
      name: registration.name,
      phone: registration.phone,
      email: registration.email,
      address: registration.address,
      description: registration.description,
      operatingLocations: registration.operatingLocations,
      fleetSize: registration.fleetSize,
      coverImage: registration.coverImage,
    );
    return true;
  }

  Future<bool> _registerTravelAgency(BuildContext context) async {
    final registration = await openTravelAgencyRegistration(context);
    if (registration == null) return false;
    if (Firebase.apps.isNotEmpty)
      try {
        setState(() => _authFlowInProgress = true);
        await _auth.register(
          email: registration.email,
          password: registration.password,
          role: SafarUserRole.travelAgency,
          displayName: registration.ownerName,
          phone: registration.ownerPhone,
          businessProfile: {
            'ownerName': registration.ownerName,
            'ownerEmail': registration.ownerEmail,
            'ownerPhone': registration.ownerPhone,
            'businessName': registration.name,
            'email': registration.email,
            'phone': registration.phone,
            'address': registration.address,
            'description': registration.description,
            'operatingAreas': registration.operatingAreas,
            'coverImageRef': registration.coverImage,
          },
        );
        await _auth.signOut();
      } catch (error) {
        if (mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(_authMessage(error))));
        return false;
      } finally {
        if (mounted) setState(() => _authFlowInProgress = false);
      }
    _travelAgency.registerAgency(
      ownerName: registration.ownerName,
      ownerEmail: registration.ownerEmail,
      ownerPhone: registration.ownerPhone,
      name: registration.name,
      phone: registration.phone,
      email: registration.email,
      address: registration.address,
      description: registration.description,
      operatingAreas: registration.operatingAreas,
      coverImage: registration.coverImage,
    );
    return true;
  }

  Future<void> _signOut() async {
    await _publicProviderSubscription?.cancel();
    _publicProviderSubscription = null;
    await _rentalFleetSubscription?.cancel();
    _rentalFleetSubscription = null;
    await _travelerRentalSubscription?.cancel();
    _travelerRentalSubscription = null;
    await _rentalBookingsSubscription?.cancel();
    _rentalBookingsSubscription = null;
    await _stayBookingsSubscription?.cancel();
    _stayBookingsSubscription = null;
    await _reviewsSubscription?.cancel();
    _reviewsSubscription = null;
    _bookings.persistStayApproval = null;
    _bookings.persistStayPaymentVerification = null;
    _bookings.persistStayRejection = null;
    await _travelerAgencySubscription?.cancel();
    _travelerAgencySubscription = null;
    await _travelAgency.detach();
    _bookings.persistTravelerStatus = null;
    _bookings.persistStayCheckIn = null;
    _bookings.persistStayCheckOut = null;
    _bookings.persistWalkIn = null;
    _bookings.persistStayExtension = null;
    _bookings.persistStayReview = null;
    _bookings.persistStayReviewResponse = null;
    _bookings.persistStayReviewReport = null;
    if (!_demoSession && Firebase.apps.isNotEmpty) await _auth.signOut();
    setState(() {
      _demoSession = false;
      _role = _DemoRole.traveler;
      _travelerName = '';
      _profileUid = null;
      _profileFuture = null;
      _travelerUid = null;
      for (final property in _travelerGuestHouses) {
        property.dispose();
      }
      _travelerGuestHouses = [];
      _bookings.dispose();
      _bookings = DemoBookingRepository(ownerSamples: _property.seedBookings());
    });
  }

  @override
  void dispose() {
    _rentalFleetSubscription?.cancel();
    _travelerRentalSubscription?.cancel();
    _stayBookingsSubscription?.cancel();
    _reviewsSubscription?.cancel();
    _rentalBookingsSubscription?.cancel();
    _bookings.dispose();
    _rentalCompany.dispose();
    _travelerAgencySubscription?.cancel();
    _publicProviderSubscription?.cancel();
    _travelAgency.dispose();
    _demoProperty.dispose();
    _registeredProperty?.dispose();
    for (final property in _travelerGuestHouses) {
      property.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Safar AI',
      debugShowCheckedModeBanner: false,
      theme: safarTheme(Brightness.light),
      darkTheme: safarTheme(Brightness.dark),
      themeMode: _appearance,
      home: _demoSession
          ? _dashboard()
          : Firebase.apps.isEmpty
          ? _welcomeScreen()
          : StreamBuilder<User?>(
              stream: _auth.authStateChanges,
              initialData: _auth.currentUser,
              builder: (context, authSnapshot) {
                final user = _auth.currentUser;
                // Keep the welcome route owner mounted while a provider picker
                // or registration form is open. Replacing this subtree used to
                // dispose the caller before its login/navigation future ended.
                if (_authFlowInProgress || user == null) {
                  return _welcomeScreen();
                }
                if (safarEmailOtpEnabled && !user.emailVerified) {
                  return EmailOtpScreen(
                    key: ValueKey('verify-${user.uid}'),
                    onVerified: () => setState(() {
                      _profileUid = null;
                      _profileFuture = null;
                    }),
                    onCancel: _signOut,
                  );
                }
                if (_profileUid != user.uid || _profileFuture == null) {
                  _profileUid = user.uid;
                  _profileFuture = _loadSessionProfile(user.uid);
                }
                return FutureBuilder<SafarUserProfile?>(
                  future: _profileFuture,
                  builder: (context, profileSnapshot) {
                    if (profileSnapshot.connectionState != ConnectionState.done)
                      return const Scaffold(
                        body: Center(child: CircularProgressIndicator()),
                      );
                    if (profileSnapshot.hasError) {
                      return Scaffold(
                        appBar: AppBar(title: const Text('Safar')),
                        body: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  'Your account could not be loaded. Check your connection and try again.',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: () => setState(() {
                                    _profileFuture = null;
                                  }),
                                  child: const Text('Retry'),
                                ),
                                TextButton(
                                  onPressed: _signOut,
                                  child: const Text('Back to Sign In'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }
                    final profile = profileSnapshot.data;
                    if (profile == null || !profile.isComplete) {
                      return _welcomeScreen(incompleteProfile: true);
                    }
                    _role = switch (profile.role) {
                      SafarUserRole.traveler => _DemoRole.traveler,
                      SafarUserRole.guestHouse => _DemoRole.owner,
                      SafarUserRole.carRental => _DemoRole.rentalCompany,
                      SafarUserRole.travelAgency => _DemoRole.travelAgency,
                    };
                    _travelerName = profile.displayName;
                    return _dashboard();
                  },
                );
              },
            ),
    );
  }

  Widget _welcomeScreen({bool incompleteProfile = false}) => SafarWelcome(
    onEnter: _enter,
    onRegisterGuestHouse: _register,
    onRegisterRentalCompany: _registerRentalCompany,
    onRegisterTravelAgency: _registerTravelAgency,
    onLogin: _login,
    onTravelerRegister: _registerTraveler,
    onGoogleTraveler: _googleTraveler,
    onAppleTraveler: _appleTraveler,
    onPasswordReset: _passwordReset,
    incompleteProfile: incompleteProfile,
  );

  Widget _dashboard() => LazyIndexedStack(
    key: ValueKey(_demoSession ? 'demo-session' : _auth.currentUser?.uid),
    index: _role.index,
    builders: [
      (context) => TickerMode(
        enabled: _role == _DemoRole.traveler,
        child: ScaffoldMessenger(
          child: ListenableBuilder(
            listenable: Listenable.merge([_bookings, _property]),
            builder: (context, child) => TravelerHome(
              liveCatalog: _travelerUid != null,
              bookingRepository: _bookings,
              property: _property,
              guestHouses: _travelerGuestHouses,
              loadingStays: _loadingStays,
              stayLoadFailed: _stayLoadFailed,
              onRetryStays: () {
                final uid = _travelerUid;
                if (uid == null) return;
                setState(() {
                  _loadingStays = true;
                  _stayLoadFailed = false;
                });
                unawaited(_refreshTravelerCatalog(uid));
              },
              onStayBookingCreated: _travelerUid == null
                  ? null
                  : (booking) async {
                      if (booking.details?.service.kind ==
                          ReservationKind.car) {
                        await _rentalBookings.create(booking, _travelerUid!);
                        return;
                      }
                      if (booking.details?.service.kind ==
                          ReservationKind.tour) {
                        await _agencyBookings.create(booking, _travelerUid!);
                        return;
                      }
                      final ownerId = booking.details?.propertyId;
                      if (_travelerGuestHouses.any(
                        (property) => property.propertyId == ownerId,
                      )) {
                        await _stayBookings.create(
                          booking,
                          travelerUid: _travelerUid!,
                        );
                      }
                    },
              onBookingStatusChanged: _changeTravelerBookingStatus,
              initialName: _travelerName,
              onPersistSave: (name) async {
                final uid = _travelerUid;
                if (uid != null) {
                  await _profiles.updateUserProfile(uid, displayName: name);
                  await _auth.currentUser?.updateDisplayName(name);
                }
              },
              appearance: _appearance,
              onAppearanceChanged: _changeAppearance,
              onSignOut: _signOut,
              onSwitchToOwner: () => _switchRole(_DemoRole.owner),
            ),
          ),
        ),
      ),
      (context) => TickerMode(
        enabled: _role == _DemoRole.owner,
        child: ScaffoldMessenger(
          child: GuestHouseOwnerShell(
            key: ValueKey(_property.propertyId),
            repository: _bookings,
            property: _property,
            active: _role == _DemoRole.owner,
            appearance: _appearance,
            onAppearanceChanged: _changeAppearance,
            onSwitchToTraveler: () => _switchRole(_DemoRole.traveler),
            onSignOut: _signOut,
          ),
        ),
      ),
      (context) => TickerMode(
        enabled: _role == _DemoRole.rentalCompany,
        child: RentalCompanyShell(
          repository: _rentalCompany,
          onSignOut: _signOut,
          onSwitchToTraveler: () => _switchRole(_DemoRole.traveler),
          appearance: _appearance,
          onAppearanceChanged: _changeAppearance,
        ),
      ),
      (context) => TickerMode(
        enabled: _role == _DemoRole.travelAgency,
        child: TravelAgencyShell(
          repository: _travelAgency,
          onSignOut: _signOut,
          onSwitchToTraveler: () => _switchRole(_DemoRole.traveler),
          appearance: _appearance,
          onAppearanceChanged: _changeAppearance,
        ),
      ),
    ],
  );
}

String _authMessage(Object error) {
  if (error is EmailVerificationRequiredException)
    return 'Verify your email before continuing.';
  if (error is EmailVerificationCancelledException)
    return 'Email verification was cancelled. You can resume registration with the same email and password.';
  if (error is ArgumentError) return error.message.toString();
  if (error is RegistrationCoverException) return error.message;
  if (error is ExistingRegistrationEmailException) {
    return 'This email is already registered. Use the original sign-in method, reset your password from Log in, or use a different email to create a new account.';
  }
  if (error is PhotoReadException) {
    return error.message.isEmpty
        ? 'Safar could not read the selected image. Choose it again.'
        : error.message;
  }
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'email-already-in-use' =>
        'An account with this email already exists. Log in instead.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' =>
        'Choose a stronger password with at least 8 characters.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'invalid-login-credentials' => 'Email or password is incorrect.',
      'user-disabled' => 'This account is disabled. Contact Safar support.',
      'operation-not-allowed' =>
        'This sign-in method is not enabled in Firebase.',
      'web-context-canceled' ||
      'popup-closed-by-user' ||
      'canceled' => 'Sign-in was canceled. You can try again.',
      'account-exists-with-different-credential' => 'This email already uses another sign-in method. Use your original method to log in.',
      'invalid-oauth-client-id' ||
      'invalid-oauth-provider' ||
      'missing-or-invalid-nonce' =>
        'Apple sign-in is not configured correctly. Contact Safar support.',
      'too-many-requests' => 'Too many attempts. Wait a little and try again.',
      'network-request-failed' =>
        'Network error. Check your connection and try again.',
      _ => 'Authentication could not be completed. Please try again.',
    };
  }
  if (error is FirebaseException && error.plugin == 'firebase_storage') {
    return switch (error.code) {
      'unauthorized' =>
        'Image upload was denied. Check the deployed Storage rules.',
      'bucket-not-found' || 'no-default-bucket' =>
        'Firebase Storage is not configured for this project yet.',
      'object-not-found' => 'Firebase Storage could not save or find the uploaded photo. Check that the project’s Storage bucket is set up, then retry with the same email.',
      'canceled' => 'Image upload was canceled.',
      _ => 'Image upload failed. Check your connection and try again.',
    };
  }
  if (error is FirebaseException &&
      (error.code == 'unavailable' || error.code == 'deadline-exceeded'))
    return 'Network error while saving your profile. Retry the registration with the same email.';
  if (error is FirebaseException && error.code == 'permission-denied')
    return 'Firestore denied the profile write. Confirm that the deployed rules allow owner profile creation.';
  if (error is SelectedRoleMismatchException ||
      error is ProfileRoleMismatchException)
    return 'This account is registered for a different Safar role.';
  if (error is IncompleteSafarProfileException)
    return 'Your profile is incomplete. Retry registration with the same email to finish setup.';
  if (error is GoogleSignInException) {
    return googleSignInFailureMessage(error);
  }
  if (error is GoogleTokenUnavailableException)
    return 'Google sign-in could not get an authentication token. Try again.';
  return 'Your account could not be completed. Check your connection and try again.';
}
