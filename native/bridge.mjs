import { Capacitor } from '@capacitor/core';
import { Filesystem, Directory } from '@capacitor/filesystem';
import { Share } from '@capacitor/share';
import { App } from '@capacitor/app';
if (Capacitor.isNativePlatform()) {
  window.KharchaNative = {
    async exportFile(name, content, mime) {
      const blob = new Blob([content], {type:mime});
      const data = await new Promise((resolve,reject)=>{const reader=new FileReader();reader.onload=()=>resolve(String(reader.result).split(',')[1]);reader.onerror=reject;reader.readAsDataURL(blob)});
      const result = await Filesystem.writeFile({path:name.replace(/[^a-zA-Z0-9._-]/g,'_'),data,directory:Directory.Cache});
      await Share.share({title:name,files:[result.uri],dialogTitle:'Save or share Kharcha file'});
    }
  };
  App.addListener('backButton',()=>window.dispatchEvent(new CustomEvent('kharcha-back')));
}
