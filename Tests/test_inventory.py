import csv,json,re,pathlib
root=pathlib.Path(__file__).resolve().parents[1]
rows=json.loads((root/'Docs/feature_inventory.json').read_text(encoding='utf-8'))
with (root/'Docs/feature_inventory.csv').open(encoding='utf-8',newline='') as f:
    csvrows=list(csv.DictReader(f))
assert len(rows)==len(csvrows)==122
assert all({k:str(v) for k,v in a.items()}==b for a,b in zip(rows,csvrows))
ids=[r['id'] for r in rows];assert len(set(ids))==len(ids)
catalog=(root/'Sources/FeatureCatalog.inc').read_text(encoding='utf-8')
entries=re.findall(r'^\{\s*@"([^"]+)",\s*@"[^"]+",\s*@"([^"]+)"',catalog,re.M)
visible=[key for key, title in entries]
assert len(visible)==len(set(visible))
assert set(visible)=={r['id'] for r in rows if r['state']!='excluded'}
assert dict(entries)=={r['id']:r['title'] for r in rows if r['state']!='excluded'}
for r in rows:
    if r['state']=='restricted':
        assert re.search(r'^\{\s*@"'+re.escape(r['id'])+r'".*ARES_RESTRICTED',catalog,re.M)
print('PASS: 122 inventory entries, unique IDs, CSV/JSON/catalog agreement, exclusions and restrictions')

context=(root/'Sources/AresContextEntries.inc').read_text(encoding='utf-8')
context_ids=re.findall(r'@"([^"]+)"',context)
assert len(context_ids)==len(set(context_ids))==20
assert set(context_ids)<=set(visible)
assert all(next(r for r in rows if r['id']==i)['state'] in {'planned','host_partial'} for i in context_ids)
print('PASS: contextual actions remain in inventory without duplicate settings switches')

partial={r['id'] for r in rows if r['state']=='host_partial'}
assert partial=={'AudCallConfirmation','VidCallConfirmation','HideChatBanner','NoDiscoverStories','PauseGesture','NoCallButton','NoVideoCallButton','FeedNoStoryBanner','NoCreateStory','MusicDownload','DownloadAudio','AddCbAction','OpenFromLink','SafariRedirect','NoTyping','DisableSwipeToCam','HidePeerBanner','AutoCheckCb','DownloadViaChips','BackgroundSupport','ClearCache','AutoClearCache','DiscNoMain','DiscNoAudios','DiscNoClips','DiscNoGames','DiscNoGoods','DiscNoGroups','DiscNoMiniApps','DiscNoNews','DiscNoPeople','DiscNoVideos','RemoveDocs','RemoveFaves','RemoveQrScan','RemoveSupport','RemoveSecurity','RemoveVKPay','FeedNoFriends','FeedNoMiniApps','FeedNoClips','FeedNoVKVids','NoAds','ProfilePic','ProfileInfo','ShowPlatform','FeedCopy','RedesignedTabs','DisableMarusya','StartupTab','MsgBadge','ActiveTabs','InactiveTabs','FeedPostAsImage','HideWidgets','DisableTracking','CopyRepostsText','OpenArticle','FeedTranslate','TranslateText','LanguageHeader','EcoGraffities','FeedDownload','DownloadImage','CopyLink','DownloadAllImages','DownloadStories','DownloadStory','DownloadAllStories','FeedNoCreators', 'ShowPollAnswers', 'ModifyNotch', 'NotchText', 'NotchImage', 'NativeProgress', 'SendGraffiti', 'VideoDownload', 'DownloadVideo', 'ClipsDownload', 'DownloadClip', 'DownloadChapter', 'DownloadVoice', 'NoSsDetection'}
assert sum(r['state']=='planned' for r in rows)==23
assert sum(r['state']=='excluded' for r in rows)==11
assert next(r for r in rows if r['id']=='NotifyUpdates')['state']=='excluded'
assert 'NotifyUpdates' not in visible
assert not (root/'Sources/AresUpdateCheck.m').exists()
print('PASS: 83 partial entries, 23 planned entries, 11 exclusions; no update notification or premature promotion')

assert {r['id'] for r in rows if r['state']=='local_source'}=={'ExportPreferences','ImportPreferences','OpenInAppSafari','ResetSettings','LocalDiagnostics'}
assert {'ImportedAudios','LocalAudioExport','AudioDeleteConfirmation'}<={r['id'] for r in rows if r['state']=='excluded'}
assert next(r for r in rows if r['id']=='MusicDownload')['state']=='host_partial'
assert next(r for r in rows if r['id']=='DownloadViaChips')['state']=='host_partial'
ui=(root/'Sources/AresUI.m').read_text(encoding='utf-8')
assert 'AresAudioLibrary' not in ui
assert 'chooseLocalAudio' not in ui
print('PASS: standalone audio library and local import removed; track integration not misreported')

required={'NoMusicRestricts','UnBlacklist','UnNSFW'}
assert required<={r['id'] for r in rows if r['state']=='planned'}
assert not any(r['state']=='restricted' for r in rows)
assert all(re.search(r'^\{\s*@"'+re.escape(i)+r'".*ARES_UNIMPLEMENTED',catalog,re.M) for i in required)
print('PASS: three remaining requested features stay planned; screenshot adapter remains partial')


prefs=(root/'Sources/AresPreferences.m').read_text(encoding='utf-8')
body=prefs.split('dispatch_once(&once,^{keys=@[',1)[1].split('];',1)[0]
persisted=set(re.findall(r'@"([^"]+)"',body))
assert len(persisted)==30 and persisted<=partial
assert not persisted&required
assert 'NoSsDetection' not in persisted
assert not persisted&set(context_ids)
assert not persisted&{'AutoCheckCb','AutoClearCache','BackgroundSupport','MusicDownload','DownloadViaChips','NoTyping'}
print('PASS: persisted visual allowlist consists only of existing independent partial UI adapters')
