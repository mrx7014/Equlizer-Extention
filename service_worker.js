/* Equalizer Extension — background service worker */
'use strict';

chrome.runtime.onInstalled.addListener(() => {
  chrome.storage.sync.get({ enabled: true }, (stored) => {
    if (typeof stored.enabled !== 'boolean') chrome.storage.sync.set({ enabled: true });
  });
});

chrome.commands.onCommand.addListener((command) => {
  if (command !== 'toggle-eq') return;
  chrome.storage.sync.get({ enabled: true }, (stored) => {
    chrome.storage.sync.set({ enabled: !stored.enabled });
  });
});
