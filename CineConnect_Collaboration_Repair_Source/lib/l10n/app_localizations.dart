import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bn.dart';
import 'app_localizations_en.dart';
import 'app_localizations_gu.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_kn.dart';
import 'app_localizations_ml.dart';
import 'app_localizations_mni.dart';
import 'app_localizations_mr.dart';
import 'app_localizations_or.dart';
import 'app_localizations_pa.dart';
import 'app_localizations_ta.dart';
import 'app_localizations_te.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('bn'),
    Locale('en'),
    Locale('gu'),
    Locale('hi'),
    Locale('kn'),
    Locale('ml'),
    Locale('mni'),
    Locale('mr'),
    Locale('or'),
    Locale('pa'),
    Locale('ta'),
    Locale('te')
  ];

  /// No description provided for @homeSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search professionals, movies, influencers, workshops, classifieds…'**
  String get homeSearchHint;

  /// No description provided for @homeSearchCategories.
  ///
  /// In en, this message translates to:
  /// **'Search categories'**
  String get homeSearchCategories;

  /// No description provided for @homeMatchingResults.
  ///
  /// In en, this message translates to:
  /// **'Matching movies and professionals'**
  String get homeMatchingResults;

  /// No description provided for @homeNoMatchingResults.
  ///
  /// In en, this message translates to:
  /// **'No matching movies or professionals found in the currently loaded records.'**
  String get homeNoMatchingResults;

  /// No description provided for @homeBuzzingMovies.
  ///
  /// In en, this message translates to:
  /// **'Buzzing Movies'**
  String get homeBuzzingMovies;

  /// No description provided for @homeMoviesEmpty.
  ///
  /// In en, this message translates to:
  /// **'Movie thumbnails will appear here when movie records with poster or thumbnail URLs are available in Supabase.'**
  String get homeMoviesEmpty;

  /// No description provided for @homeYourInterests.
  ///
  /// In en, this message translates to:
  /// **'Explore Your Crafts'**
  String get homeYourInterests;

  /// No description provided for @commonViewAll.
  ///
  /// In en, this message translates to:
  /// **'View all →'**
  String get commonViewAll;

  /// No description provided for @homeIndustryProfessionals.
  ///
  /// In en, this message translates to:
  /// **'Talk of the Industry Professionals'**
  String get homeIndustryProfessionals;

  /// No description provided for @homeProfessionalsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Professional cards will appear when professional directory records are available.'**
  String get homeProfessionalsEmpty;

  /// No description provided for @homeHeadline.
  ///
  /// In en, this message translates to:
  /// **'Your craft. Your people. Your next story.'**
  String get homeHeadline;

  /// No description provided for @homeSubhead.
  ///
  /// In en, this message translates to:
  /// **'Discover professionals, learning, opportunities and the latest from Cinema Buzz.'**
  String get homeSubhead;

  /// No description provided for @interestActors.
  ///
  /// In en, this message translates to:
  /// **'Actors'**
  String get interestActors;

  /// No description provided for @interestDirectors.
  ///
  /// In en, this message translates to:
  /// **'Directors'**
  String get interestDirectors;

  /// No description provided for @interestDop.
  ///
  /// In en, this message translates to:
  /// **'DOP'**
  String get interestDop;

  /// No description provided for @interestScriptWriters.
  ///
  /// In en, this message translates to:
  /// **'Script Writers'**
  String get interestScriptWriters;

  /// No description provided for @interestMovieReviews.
  ///
  /// In en, this message translates to:
  /// **'Movie Reviews'**
  String get interestMovieReviews;

  /// No description provided for @homeExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get homeExplore;

  /// No description provided for @homeLiveData.
  ///
  /// In en, this message translates to:
  /// **'Live data'**
  String get homeLiveData;

  /// No description provided for @homeNoData.
  ///
  /// In en, this message translates to:
  /// **'No records are available yet.'**
  String get homeNoData;

  /// No description provided for @commonSearchRecords.
  ///
  /// In en, this message translates to:
  /// **'Search and filter Supabase records'**
  String get commonSearchRecords;

  /// No description provided for @commonExplorePrefix.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get commonExplorePrefix;

  /// No description provided for @commonLiveData.
  ///
  /// In en, this message translates to:
  /// **'Live data'**
  String get commonLiveData;

  /// No description provided for @commonNoRecordsSetup.
  ///
  /// In en, this message translates to:
  /// **'No records returned. Run the included Supabase migration and seed script, then check table access policies.'**
  String get commonNoRecordsSetup;

  /// No description provided for @commonSupabaseNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Supabase is not configured yet. Follow the README setup steps.'**
  String get commonSupabaseNotConfigured;

  /// No description provided for @commonPageNotConnected.
  ///
  /// In en, this message translates to:
  /// **'This page is included in the navigation map. Connect its form actions and table-specific workflows before production release.'**
  String get commonPageNotConnected;

  /// No description provided for @pageDiscoverSubhead.
  ///
  /// In en, this message translates to:
  /// **'Learn. Connect. Create. Move your craft forward.'**
  String get pageDiscoverSubhead;

  /// No description provided for @pageCinemaHubSubhead.
  ///
  /// In en, this message translates to:
  /// **'Plan productions, manage media and explore film services.'**
  String get pageCinemaHubSubhead;

  /// No description provided for @pageCraftsSubhead.
  ///
  /// In en, this message translates to:
  /// **'Explore cinema crafts and discover professionals.'**
  String get pageCraftsSubhead;

  /// No description provided for @pageClassifiedsSubhead.
  ///
  /// In en, this message translates to:
  /// **'Find production services, equipment and locations.'**
  String get pageClassifiedsSubhead;

  /// No description provided for @pageAcademySubhead.
  ///
  /// In en, this message translates to:
  /// **'Classroom workshops and online craft classes.'**
  String get pageAcademySubhead;

  /// No description provided for @pageMessagesTitle.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get pageMessagesTitle;

  /// No description provided for @pageMessagesSubhead.
  ///
  /// In en, this message translates to:
  /// **'Conversations and message requests.'**
  String get pageMessagesSubhead;

  /// No description provided for @pageProfileSubhead.
  ///
  /// In en, this message translates to:
  /// **'Your professional journey.'**
  String get pageProfileSubhead;

  /// No description provided for @pageWorkOpportunitiesSubhead.
  ///
  /// In en, this message translates to:
  /// **'Project calls, auditions and collaboration opportunities.'**
  String get pageWorkOpportunitiesSubhead;

  /// No description provided for @pageHomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get pageHomeTitle;

  /// No description provided for @pageDiscoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get pageDiscoverTitle;

  /// No description provided for @pageCreateTitle.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get pageCreateTitle;

  /// No description provided for @pageCinemaHubTitle.
  ///
  /// In en, this message translates to:
  /// **'Production Ready'**
  String get pageCinemaHubTitle;

  /// No description provided for @pageProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get pageProfileTitle;

  /// No description provided for @pageCraftsTitle.
  ///
  /// In en, this message translates to:
  /// **'All Crafts'**
  String get pageCraftsTitle;

  /// No description provided for @feature24Crafts.
  ///
  /// In en, this message translates to:
  /// **'All Crafts'**
  String get feature24Crafts;

  /// No description provided for @pageClassifiedsTitle.
  ///
  /// In en, this message translates to:
  /// **'Classifieds'**
  String get pageClassifiedsTitle;

  /// No description provided for @pageAcademyTitle.
  ///
  /// In en, this message translates to:
  /// **'Academy'**
  String get pageAcademyTitle;

  /// No description provided for @pageWorkOpportunitiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Work Opportunities'**
  String get pageWorkOpportunitiesTitle;

  /// No description provided for @pageDiscoverDescription.
  ///
  /// In en, this message translates to:
  /// **'Learn. Connect. Create. Move your craft forward.'**
  String get pageDiscoverDescription;

  /// No description provided for @pageCreateDescription.
  ///
  /// In en, this message translates to:
  /// **'Create and share updates, opportunities and industry calls.'**
  String get pageCreateDescription;

  /// No description provided for @pageCinemaHubDescription.
  ///
  /// In en, this message translates to:
  /// **'Production planning, media administration, film library and cinema services.'**
  String get pageCinemaHubDescription;

  /// No description provided for @pageGenericDescription.
  ///
  /// In en, this message translates to:
  /// **'Content is loaded from Cine Connect Supabase tables.'**
  String get pageGenericDescription;

  /// No description provided for @commonLiveDataLabel.
  ///
  /// In en, this message translates to:
  /// **'Live data'**
  String get commonLiveDataLabel;

  /// No description provided for @commonNoRecords.
  ///
  /// In en, this message translates to:
  /// **'No records are available yet.'**
  String get commonNoRecords;

  /// No description provided for @commonSearchHintRecords.
  ///
  /// In en, this message translates to:
  /// **'Search and filter records'**
  String get commonSearchHintRecords;

  /// No description provided for @featureCreateBuzzPost.
  ///
  /// In en, this message translates to:
  /// **'Create Cinema Buzz Post'**
  String get featureCreateBuzzPost;

  /// No description provided for @featureCreateCollaborationCall.
  ///
  /// In en, this message translates to:
  /// **'Create Collaboration Call'**
  String get featureCreateCollaborationCall;

  /// No description provided for @featureSubmitIndustryShowcase.
  ///
  /// In en, this message translates to:
  /// **'Submit Industry Showcase'**
  String get featureSubmitIndustryShowcase;

  /// No description provided for @featurePostOpportunity.
  ///
  /// In en, this message translates to:
  /// **'Post Opportunity'**
  String get featurePostOpportunity;

  /// No description provided for @featurePostClassified.
  ///
  /// In en, this message translates to:
  /// **'Post Classified'**
  String get featurePostClassified;

  /// No description provided for @featureProductionReadinessPlanner.
  ///
  /// In en, this message translates to:
  /// **'Production Readiness Planner'**
  String get featureProductionReadinessPlanner;

  /// No description provided for @featureMediaServerMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Media Server Maintenance'**
  String get featureMediaServerMaintenance;

  /// No description provided for @featureOttFilmLibrary.
  ///
  /// In en, this message translates to:
  /// **'OTT & Film Library'**
  String get featureOttFilmLibrary;

  /// No description provided for @featureMovieReviews.
  ///
  /// In en, this message translates to:
  /// **'Movie Reviews'**
  String get featureMovieReviews;

  /// No description provided for @featureAnimation3d.
  ///
  /// In en, this message translates to:
  /// **'3D & Animation'**
  String get featureAnimation3d;

  /// No description provided for @featureBookTickets.
  ///
  /// In en, this message translates to:
  /// **'Book Your Tickets'**
  String get featureBookTickets;

  /// No description provided for @featureProfessionalProfile.
  ///
  /// In en, this message translates to:
  /// **'Professional Profile'**
  String get featureProfessionalProfile;

  /// No description provided for @featureFilmography.
  ///
  /// In en, this message translates to:
  /// **'Filmography'**
  String get featureFilmography;

  /// No description provided for @featureProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get featureProjects;

  /// No description provided for @featureMedia.
  ///
  /// In en, this message translates to:
  /// **'Media'**
  String get featureMedia;

  /// No description provided for @featureAwards.
  ///
  /// In en, this message translates to:
  /// **'Awards'**
  String get featureAwards;

  /// No description provided for @featureReviewsFeedback.
  ///
  /// In en, this message translates to:
  /// **'Reviews & Feedback'**
  String get featureReviewsFeedback;

  /// No description provided for @featureEditProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get featureEditProfile;

  /// No description provided for @featureSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get featureSettings;

  /// No description provided for @featureInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get featureInbox;

  /// No description provided for @featureMessageRequests.
  ///
  /// In en, this message translates to:
  /// **'Message Requests'**
  String get featureMessageRequests;

  /// No description provided for @featureLearningHub.
  ///
  /// In en, this message translates to:
  /// **'Learning Hub'**
  String get featureLearningHub;

  /// No description provided for @featureMentorship.
  ///
  /// In en, this message translates to:
  /// **'Mentorship'**
  String get featureMentorship;

  /// No description provided for @featureResourceLibrary.
  ///
  /// In en, this message translates to:
  /// **'Resource Library'**
  String get featureResourceLibrary;

  /// No description provided for @featureDemoFilmStudio.
  ///
  /// In en, this message translates to:
  /// **'Demo Film Studio'**
  String get featureDemoFilmStudio;

  /// No description provided for @featureWorkOpportunities.
  ///
  /// In en, this message translates to:
  /// **'Work Opportunities'**
  String get featureWorkOpportunities;

  /// No description provided for @featureApplicationsSaved.
  ///
  /// In en, this message translates to:
  /// **'Applications & Saved'**
  String get featureApplicationsSaved;

  /// No description provided for @featureMyGrowth.
  ///
  /// In en, this message translates to:
  /// **'My Growth'**
  String get featureMyGrowth;

  /// No description provided for @commonRegister.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get commonRegister;

  /// No description provided for @craftDetailDescription.
  ///
  /// In en, this message translates to:
  /// **'Cinema professionals working in {craft}. Click anywhere on a professional tile to open the IMDb-style profile.'**
  String craftDetailDescription(String craft);

  /// No description provided for @craftRegistrationPending.
  ///
  /// In en, this message translates to:
  /// **'Registration for {craft} will be connected to your professional profile workflow next.'**
  String craftRegistrationPending(String craft);

  /// No description provided for @pageCraftsIntro.
  ///
  /// In en, this message translates to:
  /// **'Explore the creative crafts that bring cinema to life.'**
  String get pageCraftsIntro;

  /// No description provided for @pageCraftsMoreLabel.
  ///
  /// In en, this message translates to:
  /// **'MORE TO EXPLORE'**
  String get pageCraftsMoreLabel;

  /// No description provided for @pageCraftsMoreTitle.
  ///
  /// In en, this message translates to:
  /// **'More Cine Connect Features'**
  String get pageCraftsMoreTitle;

  /// No description provided for @pageCraftsMoreDescription.
  ///
  /// In en, this message translates to:
  /// **'Discover films and entertainment beyond the 24 crafts.'**
  String get pageCraftsMoreDescription;

  /// No description provided for @featureOttFilmLibraryDescription.
  ///
  /// In en, this message translates to:
  /// **'Browse films by language, genre and title.'**
  String get featureOttFilmLibraryDescription;

  /// No description provided for @featureExploreFilms.
  ///
  /// In en, this message translates to:
  /// **'Explore films →'**
  String get featureExploreFilms;

  /// No description provided for @featureBookTicketsDescription.
  ///
  /// In en, this message translates to:
  /// **'Browse cinema show listings.'**
  String get featureBookTicketsDescription;

  /// No description provided for @featureFindShows.
  ///
  /// In en, this message translates to:
  /// **'Find shows →'**
  String get featureFindShows;

  /// No description provided for @craftProfessionalsLimit.
  ///
  /// In en, this message translates to:
  /// **'Up to 6 professionals shown'**
  String get craftProfessionalsLimit;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navDiscover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get navDiscover;

  /// No description provided for @navCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get navCreate;

  /// No description provided for @navCinemaHub.
  ///
  /// In en, this message translates to:
  /// **'Production Ready'**
  String get navCinemaHub;

  /// No description provided for @navMessages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get navMessages;

  /// No description provided for @navProfile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// No description provided for @commonBack.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// No description provided for @commonLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get commonLanguage;

  /// No description provided for @commonNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get commonNotifications;

  /// No description provided for @languageChooseTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose your language'**
  String get languageChooseTitle;

  /// No description provided for @languageChooseSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Select a language to continue. You can change it later.'**
  String get languageChooseSubtitle;

  /// No description provided for @languageSearch.
  ///
  /// In en, this message translates to:
  /// **'Search languages'**
  String get languageSearch;

  /// No description provided for @languageNotFound.
  ///
  /// In en, this message translates to:
  /// **'No languages found.'**
  String get languageNotFound;

  /// No description provided for @languageLoadingError.
  ///
  /// In en, this message translates to:
  /// **'Unable to load languages.'**
  String get languageLoadingError;

  /// No description provided for @languageRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get languageRetry;

  /// No description provided for @commonSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get commonSearch;

  /// No description provided for @commonActors.
  ///
  /// In en, this message translates to:
  /// **'Actors'**
  String get commonActors;

  /// No description provided for @commonDirectors.
  ///
  /// In en, this message translates to:
  /// **'Directors'**
  String get commonDirectors;

  /// No description provided for @commonDop.
  ///
  /// In en, this message translates to:
  /// **'DOP'**
  String get commonDop;

  /// No description provided for @commonScriptWriters.
  ///
  /// In en, this message translates to:
  /// **'Script Writers'**
  String get commonScriptWriters;

  /// No description provided for @commonMovieReviews.
  ///
  /// In en, this message translates to:
  /// **'Movie Reviews'**
  String get commonMovieReviews;

  /// No description provided for @commonAcademy.
  ///
  /// In en, this message translates to:
  /// **'Academy'**
  String get commonAcademy;

  /// No description provided for @commonClassifieds.
  ///
  /// In en, this message translates to:
  /// **'Classifieds'**
  String get commonClassifieds;

  /// No description provided for @commonWorkOpportunities.
  ///
  /// In en, this message translates to:
  /// **'Work Opportunities'**
  String get commonWorkOpportunities;

  /// No description provided for @craftTitleDirection.
  ///
  /// In en, this message translates to:
  /// **'Direction'**
  String get craftTitleDirection;

  /// No description provided for @craftDescriptionDirection.
  ///
  /// In en, this message translates to:
  /// **'Directors who shape the story and vision.'**
  String get craftDescriptionDirection;

  /// No description provided for @craftTitleStoryAndScreenplay.
  ///
  /// In en, this message translates to:
  /// **'Story & Screenplay'**
  String get craftTitleStoryAndScreenplay;

  /// No description provided for @craftDescriptionStoryAndScreenplay.
  ///
  /// In en, this message translates to:
  /// **'Writers who create stories and screenplays.'**
  String get craftDescriptionStoryAndScreenplay;

  /// No description provided for @craftTitleActing.
  ///
  /// In en, this message translates to:
  /// **'Acting'**
  String get craftTitleActing;

  /// No description provided for @craftDescriptionActing.
  ///
  /// In en, this message translates to:
  /// **'Actors who bring characters to life.'**
  String get craftDescriptionActing;

  /// No description provided for @craftTitleCinematography.
  ///
  /// In en, this message translates to:
  /// **'Cinematography'**
  String get craftTitleCinematography;

  /// No description provided for @craftDescriptionCinematography.
  ///
  /// In en, this message translates to:
  /// **'DOPs and camera professionals shaping visuals.'**
  String get craftDescriptionCinematography;

  /// No description provided for @craftTitleLighting.
  ///
  /// In en, this message translates to:
  /// **'Lighting'**
  String get craftTitleLighting;

  /// No description provided for @craftDescriptionLighting.
  ///
  /// In en, this message translates to:
  /// **'Lighting designers and technicians.'**
  String get craftDescriptionLighting;

  /// No description provided for @craftTitleProductionDesign.
  ///
  /// In en, this message translates to:
  /// **'Production Design'**
  String get craftTitleProductionDesign;

  /// No description provided for @craftDescriptionProductionDesign.
  ///
  /// In en, this message translates to:
  /// **'Professionals creating the visual world.'**
  String get craftDescriptionProductionDesign;

  /// No description provided for @craftTitleArtDirection.
  ///
  /// In en, this message translates to:
  /// **'Art Direction'**
  String get craftTitleArtDirection;

  /// No description provided for @craftDescriptionArtDirection.
  ///
  /// In en, this message translates to:
  /// **'Art directors building sets and environments.'**
  String get craftDescriptionArtDirection;

  /// No description provided for @craftTitleSetConstruction.
  ///
  /// In en, this message translates to:
  /// **'Set Construction'**
  String get craftTitleSetConstruction;

  /// No description provided for @craftDescriptionSetConstruction.
  ///
  /// In en, this message translates to:
  /// **'Teams that build cinematic sets.'**
  String get craftDescriptionSetConstruction;

  /// No description provided for @craftTitleCostumeDesign.
  ///
  /// In en, this message translates to:
  /// **'Costume Design'**
  String get craftTitleCostumeDesign;

  /// No description provided for @craftDescriptionCostumeDesign.
  ///
  /// In en, this message translates to:
  /// **'Costume designers and stylists.'**
  String get craftDescriptionCostumeDesign;

  /// No description provided for @craftTitleMakeup.
  ///
  /// In en, this message translates to:
  /// **'Makeup'**
  String get craftTitleMakeup;

  /// No description provided for @craftDescriptionMakeup.
  ///
  /// In en, this message translates to:
  /// **'Makeup artists and character makeup teams.'**
  String get craftDescriptionMakeup;

  /// No description provided for @craftTitleHair.
  ///
  /// In en, this message translates to:
  /// **'Hair'**
  String get craftTitleHair;

  /// No description provided for @craftDescriptionHair.
  ///
  /// In en, this message translates to:
  /// **'Hair stylists and hair designers.'**
  String get craftDescriptionHair;

  /// No description provided for @craftTitleEditing.
  ///
  /// In en, this message translates to:
  /// **'Editing'**
  String get craftTitleEditing;

  /// No description provided for @craftDescriptionEditing.
  ///
  /// In en, this message translates to:
  /// **'Editors shaping story, pace and emotion.'**
  String get craftDescriptionEditing;

  /// No description provided for @craftTitleDiAndColor.
  ///
  /// In en, this message translates to:
  /// **'DI & Color'**
  String get craftTitleDiAndColor;

  /// No description provided for @craftDescriptionDiAndColor.
  ///
  /// In en, this message translates to:
  /// **'Colorists and digital intermediate artists.'**
  String get craftDescriptionDiAndColor;

  /// No description provided for @craftTitleMusic.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get craftTitleMusic;

  /// No description provided for @craftDescriptionMusic.
  ///
  /// In en, this message translates to:
  /// **'Music directors and composers.'**
  String get craftDescriptionMusic;

  /// No description provided for @craftTitleLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get craftTitleLyrics;

  /// No description provided for @craftDescriptionLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyricists creating songs and themes.'**
  String get craftDescriptionLyrics;

  /// No description provided for @craftTitleSoundDesign.
  ///
  /// In en, this message translates to:
  /// **'Sound Design'**
  String get craftTitleSoundDesign;

  /// No description provided for @craftDescriptionSoundDesign.
  ///
  /// In en, this message translates to:
  /// **'Sound designers and audio creators.'**
  String get craftDescriptionSoundDesign;

  /// No description provided for @craftTitleDubbingAndSync.
  ///
  /// In en, this message translates to:
  /// **'Dubbing & Sync'**
  String get craftTitleDubbingAndSync;

  /// No description provided for @craftDescriptionDubbingAndSync.
  ///
  /// In en, this message translates to:
  /// **'Dubbing, sync and dialogue professionals.'**
  String get craftDescriptionDubbingAndSync;

  /// No description provided for @craftTitleReRecording.
  ///
  /// In en, this message translates to:
  /// **'Re-Recording'**
  String get craftTitleReRecording;

  /// No description provided for @craftDescriptionReRecording.
  ///
  /// In en, this message translates to:
  /// **'Re-recording mixers and final sound teams.'**
  String get craftDescriptionReRecording;

  /// No description provided for @craftTitlePlaybackSinging.
  ///
  /// In en, this message translates to:
  /// **'Playback Singing'**
  String get craftTitlePlaybackSinging;

  /// No description provided for @craftDescriptionPlaybackSinging.
  ///
  /// In en, this message translates to:
  /// **'Playback singers and vocal artists.'**
  String get craftDescriptionPlaybackSinging;

  /// No description provided for @craftTitleChoreography.
  ///
  /// In en, this message translates to:
  /// **'Choreography'**
  String get craftTitleChoreography;

  /// No description provided for @craftDescriptionChoreography.
  ///
  /// In en, this message translates to:
  /// **'Choreographers and dance teams.'**
  String get craftDescriptionChoreography;

  /// No description provided for @craftTitleActionAndStunts.
  ///
  /// In en, this message translates to:
  /// **'Action & Stunts'**
  String get craftTitleActionAndStunts;

  /// No description provided for @craftDescriptionActionAndStunts.
  ///
  /// In en, this message translates to:
  /// **'Stunt coordinators and action performers.'**
  String get craftDescriptionActionAndStunts;

  /// No description provided for @craftTitleDance.
  ///
  /// In en, this message translates to:
  /// **'Dance'**
  String get craftTitleDance;

  /// No description provided for @craftDescriptionDance.
  ///
  /// In en, this message translates to:
  /// **'Dance performers and supporting teams.'**
  String get craftDescriptionDance;

  /// No description provided for @craftTitleProduction.
  ///
  /// In en, this message translates to:
  /// **'Production'**
  String get craftTitleProduction;

  /// No description provided for @craftDescriptionProduction.
  ///
  /// In en, this message translates to:
  /// **'Producers, line producers and production teams.'**
  String get craftDescriptionProduction;

  /// No description provided for @craftTitlePublicityAndDistribution.
  ///
  /// In en, this message translates to:
  /// **'Publicity & Distribution'**
  String get craftTitlePublicityAndDistribution;

  /// No description provided for @craftDescriptionPublicityAndDistribution.
  ///
  /// In en, this message translates to:
  /// **'Publicity, marketing and distribution professionals.'**
  String get craftDescriptionPublicityAndDistribution;

  /// No description provided for @craftTitleMovieReviews.
  ///
  /// In en, this message translates to:
  /// **'Movie Reviews'**
  String get craftTitleMovieReviews;

  /// No description provided for @craftDescriptionMovieReviews.
  ///
  /// In en, this message translates to:
  /// **'Read and write reviews for Telugu movies.'**
  String get craftDescriptionMovieReviews;

  /// No description provided for @craftTitleInfluencers.
  ///
  /// In en, this message translates to:
  /// **'Influencers'**
  String get craftTitleInfluencers;

  /// No description provided for @craftDescriptionInfluencers.
  ///
  /// In en, this message translates to:
  /// **'Discover cinema and entertainment influencers.'**
  String get craftDescriptionInfluencers;

  /// No description provided for @craftTitle3dAndAnimation.
  ///
  /// In en, this message translates to:
  /// **'3D & Animation'**
  String get craftTitle3dAndAnimation;

  /// No description provided for @craftDescription3dAndAnimation.
  ///
  /// In en, this message translates to:
  /// **'Explore animation and visual effects.'**
  String get craftDescription3dAndAnimation;

  /// No description provided for @craftTitleActors.
  ///
  /// In en, this message translates to:
  /// **'Actors'**
  String get craftTitleActors;

  /// No description provided for @craftTitleDirectors.
  ///
  /// In en, this message translates to:
  /// **'Directors'**
  String get craftTitleDirectors;

  /// No description provided for @craftTitleDop.
  ///
  /// In en, this message translates to:
  /// **'DOP'**
  String get craftTitleDop;

  /// No description provided for @craftTitleScriptWriters.
  ///
  /// In en, this message translates to:
  /// **'Script Writers'**
  String get craftTitleScriptWriters;

  /// No description provided for @authSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get authSignIn;

  /// No description provided for @authEmail.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get authPassword;

  /// No description provided for @authPleaseWait.
  ///
  /// In en, this message translates to:
  /// **'Please wait'**
  String get authPleaseWait;

  /// No description provided for @authCreateAccount.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get authCreateAccount;

  /// No description provided for @authAlreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? Sign in'**
  String get authAlreadyHaveAccount;

  /// No description provided for @authSwitchToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Create account'**
  String get authSwitchToSignIn;

  /// No description provided for @playerLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading video…'**
  String get playerLoading;

  /// No description provided for @playerRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get playerRetry;

  /// No description provided for @playerUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Player unavailable'**
  String get playerUnavailable;

  /// No description provided for @playerServerNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Media server URL is not configured.'**
  String get playerServerNotConfigured;

  /// No description provided for @playerPlayError.
  ///
  /// In en, this message translates to:
  /// **'Unable to play this video. Check the media server and HLS files.\n{error}'**
  String playerPlayError(String error);

  /// No description provided for @playerFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Full screen'**
  String get playerFullscreen;

  /// No description provided for @playerExitFullscreen.
  ///
  /// In en, this message translates to:
  /// **'Exit full screen'**
  String get playerExitFullscreen;

  /// No description provided for @navProductionReady.
  ///
  /// In en, this message translates to:
  /// **'Production Ready'**
  String get navProductionReady;

  /// No description provided for @pageProductionReadyTitle.
  ///
  /// In en, this message translates to:
  /// **'Production Ready'**
  String get pageProductionReadyTitle;

  /// No description provided for @pageProductionReadySubhead.
  ///
  /// In en, this message translates to:
  /// **'Plan productions, manage media and explore film services.'**
  String get pageProductionReadySubhead;

  /// No description provided for @pageProductionReadyDescription.
  ///
  /// In en, this message translates to:
  /// **'Production planning, media administration, film library and cinema services.'**
  String get pageProductionReadyDescription;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
        'bn',
        'en',
        'gu',
        'hi',
        'kn',
        'ml',
        'mni',
        'mr',
        'or',
        'pa',
        'ta',
        'te'
      ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bn':
      return AppLocalizationsBn();
    case 'en':
      return AppLocalizationsEn();
    case 'gu':
      return AppLocalizationsGu();
    case 'hi':
      return AppLocalizationsHi();
    case 'kn':
      return AppLocalizationsKn();
    case 'ml':
      return AppLocalizationsMl();
    case 'mni':
      return AppLocalizationsMni();
    case 'mr':
      return AppLocalizationsMr();
    case 'or':
      return AppLocalizationsOr();
    case 'pa':
      return AppLocalizationsPa();
    case 'ta':
      return AppLocalizationsTa();
    case 'te':
      return AppLocalizationsTe();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
