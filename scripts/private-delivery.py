"""One-shot private IPA delivery; GitHub holds only metadata and encrypted RPC.

The IPA is transferred directly to the owner's prepared destination by the
unchanged Library uploader. No artifact or release upload is performed.
"""
import base64, contextlib, hashlib, io, json, os, shutil, sys, tempfile, time
import urllib.error, urllib.parse, urllib.request
from pathlib import Path
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from delivery_crypto import seal, unseal

REPO = 'HonorableLordFishy/Elsepin'
BRANCH = 'codex/build103-private-package'
RUN = os.environ['GITHUB_RUN_ID'] + '-' + os.environ['GITHUB_RUN_ATTEMPT']
ROOT = '.private-delivery/' + RUN
TOKEN = os.environ['GH_TOKEN']
PRIVATE = rsa.generate_private_key(public_exponent=65537, key_size=3072)
RECIPIENT = serialization.load_pem_public_key(Path('scripts/delivery-recipient.pem').read_bytes())

def api(path, payload=None):
    request = urllib.request.Request(
        'https://api.github.com/repos/' + REPO + '/contents/' + path,
        data=None if payload is None else json.dumps(payload).encode(),
        headers={'Authorization':'Bearer '+TOKEN,'Accept':'application/vnd.github+json',
                 'Content-Type':'application/json','X-GitHub-Api-Version':'2022-11-28'},
        method='GET' if payload is None else 'PUT')
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        if payload is None and error.code == 404:
            return None
        raise RuntimeError('Repository mailbox request failed') from None

def publish(name, value):
    api(ROOT+'/'+name+'.json', {'branch':BRANCH,'message':'Record private packaging '+name,
        'content':base64.b64encode(json.dumps(value).encode()).decode()})

def wait_response(name):
    deadline=time.monotonic()+1200
    while time.monotonic()<deadline:
        response=api(ROOT+'/'+name+'.json?ref='+urllib.parse.quote(BRANCH,safe=''))
        if response is not None:
            sealed=json.loads(base64.b64decode(response['content']))
            return unseal(sealed,PRIVATE,RUN+'/'+name)
        time.sleep(10)
    raise RuntimeError('Private delivery timed out')

class Relay:
    def call_tool(self, connector, name, arguments):
        if connector!='connector_openai_library' or name not in {'prepare_uploads','finalize_uploads'}:
            raise RuntimeError('Unsupported delivery operation')
        # Remote paths are unavailable in ChatGPT's workspace; reserve a direct transfer.
        if name=='prepare_uploads':
            for item in arguments['uploads']:
                item.pop('workspace_path',None)
        publish(name,seal(arguments,RECIPIENT,RUN+'/'+name))
        response=wait_response(name+'-response')
        if response.get('isError'):
            raise RuntimeError('Private delivery reservation or finalization failed')
        return response

def main():
    if os.environ['GITHUB_REPOSITORY']!=REPO or os.environ['GITHUB_REF_NAME']!=BRANCH:
        raise RuntimeError('Wrong delivery repository or branch')
    ipa=Path(sys.argv[1]).resolve()
    with tempfile.TemporaryDirectory(prefix='private-ipa-',dir=os.environ['RUNNER_TEMP']) as directory:
        directory=Path(directory)
        staged=directory/'Elsepin-2.6.1-build-103.ipa'
        shutil.copyfile(ipa,staged)
        digest=hashlib.sha256(staged.read_bytes()).hexdigest()
        publish('ready', {'run_id':RUN,'source_sha':os.environ['GITHUB_SHA'],
            'file_name':staged.name,'size_bytes':staged.stat().st_size,'sha256':digest,
            'public_key':PRIVATE.public_key().public_bytes(serialization.Encoding.PEM,
                           serialization.PublicFormat.SubjectPublicKeyInfo).decode()})
        bootstrap=wait_response('bootstrap')
        expected={'library_upload.py','library_hosted_apps.py','library_file_transfer.py'}
        if set(bootstrap)!=expected:
            raise RuntimeError('Invalid delivery helpers')
        for name,content in bootstrap.items():
            (directory/name).write_text(content)
        sys.path.insert(0,str(directory))
        from library_upload import LibraryUploadWorkflow, SignedUrlUploader
        from library_file_transfer import LibraryFileMaterializer
        with contextlib.redirect_stdout(io.StringIO()):
            result=LibraryUploadWorkflow(apps_client=Relay(),materializer=LibraryFileMaterializer(),
                uploader=SignedUrlUploader(),state_parent=directory).run({'uploads':[{
                    'local_path':str(staged),'purpose':'create_library_file','library_artifact_type':'other'}]})
        if any(item.get('status')!='succeeded' for item in result['results']):
            raise RuntimeError('Private delivery did not complete')
        publish('complete',{'run_id':RUN,'source_sha':os.environ['GITHUB_SHA'],
            'file_name':staged.name,'size_bytes':staged.stat().st_size,'sha256':digest,'status':'succeeded'})
        print('Private delivery completed; no GitHub artifact uploaded.')
    ipa.unlink(missing_ok=True)

if __name__=='__main__':
    try:
        main()
    except Exception:
        # Transport diagnostics can contain signed URLs; keep them out of public logs.
        print('Private packaging delivery failed. No IPA was published to GitHub.',file=sys.stderr)
        sys.exit(1)
