type Request = { method?: string }
type Response = { status(code:number): Response; setHeader(name:string,value:string):void; end(body?:string):void }
const prefix='https://github.com/fbsdfb053-commits/menuhub/releases/download/v'
export default async function handler(req:Request,res:Response){
  if(req.method!=='GET'&&req.method!=='HEAD'){res.setHeader('Allow','GET, HEAD');return res.status(405).end('Método não permitido.')}
  let url=prefix+'1.3.7/app-release.apk'
  try{
    const response=await fetch('https://raw.githubusercontent.com/fbsdfb053-commits/menuhub/app-android/mobile/update.json?refresh='+Date.now(),{cache:'no-store',signal:AbortSignal.timeout(5000)})
    if(response.ok){
      const manifest=await response.json() as {version?:string;apk_url?:string}
      const version=String(manifest.version||'')
      if(/^\d+\.\d+\.\d+$/.test(version)&&manifest.apk_url===prefix+version+'/app-release.apk')url=manifest.apk_url
    }
  }catch{/* Keep the last verified published APK available. */}
  res.setHeader('Cache-Control','no-store')
  res.setHeader('Location',url)
  return res.status(302).end()
}
