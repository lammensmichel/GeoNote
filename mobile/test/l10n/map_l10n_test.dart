import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/screens/map_screen.dart';

/// Textes de l'onglet Carte traduits (ticket #3).
void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));
  final nl = lookupAppLocalizations(const Locale('nl'));
  final en = lookupAppLocalizations(const Locale('en'));
  final now = DateTime(2026, 12, 23, 12);

  test('dernière note d\'un lieu animé', () {
    expect(eventLastNote(fr, now.subtract(const Duration(minutes: 2)), now), 'En ce moment');
    expect(eventLastNote(fr, now.subtract(const Duration(minutes: 12)), now), 'Dernière note il y a 12 min');
    expect(eventLastNote(fr, now.subtract(const Duration(minutes: 90)), now), 'Dernière note il y a 1 h');
    expect(eventLastNote(en, now.subtract(const Duration(minutes: 12)), now), 'Last note 12 min ago');
    expect(eventLastNote(nl, now.subtract(const Duration(hours: 2)), now), 'Laatste notitie 2 u geleden');
    expect(eventLastNote(nl, now, now), 'Nu');
  });

  test('résumé d\'un lieu animé : singulier et pluriel', () {
    expect(fr.mapEventSummary(fr.activityPosts(3), fr.mapEventPeople(2)),
        '3 notes de 2 personnes dans les 2 dernières heures.');
    expect(en.mapEventSummary(en.activityPosts(3), en.mapEventPeople(1)), '3 notes from 1 person in the last 2 hours.');
    expect(nl.mapEventPeople(2), '2 personen');
  });

  test('fiche d\'une note sur la carte', () {
    expect(fr.mapCardStats(fr.profileNoteLikes(1), fr.noteCommentCount(0)), "1 j'aime · 0 commentaire · Voir la note");
    expect(fr.noteCommentCount(2), '2 commentaires');
    expect(en.mapCardStats(en.profileNoteLikes(2), en.noteCommentCount(1)), '2 likes · 1 comment · View note');
    expect(nl.noteCommentCount(1), '1 reactie');
    expect(fr.mapUnlikeSemantics(fr.profileNoteLikes(3)), "Je n'aime plus, 3 j'aime");
    expect(en.mapLikeSemantics(en.profileNoteLikes(1)), 'Like, 1 like');
  });

  test('bulles et lecteur d\'écran', () {
    expect(fr.mapPinSemantics('alice', 'Bonjour'), 'Note de alice : Bonjour');
    expect(en.mapCluster(en.activityPosts(4)), '4 notes here, tap to zoom in');
    expect(nl.mapEventPin(nl.activityPosts(5)), 'Hier gebeurt iets · 5 notities');
    expect(fr.mapUserProfile('bob'), 'Profil de bob');
    expect(en.mapFilterSemantics('#jazz'), 'Filter #jazz, tap to remove');
  });
}
