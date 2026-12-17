# Rigenera il progetto Xcode dai file presenti nelle cartelle.
import glob, os
os.chdir(os.path.join(os.path.dirname(__file__), ".."))
def cfg(i, d):
    body = " ".join(f'{k} = "{v}";' for k, v in d.items())
    return f'{i} = {{isa = XCBuildConfiguration; name = Release; buildSettings = {{{body}}};}};'
base = dict(SDKROOT="macosx", MACOSX_DEPLOYMENT_TARGET="26.0", SWIFT_VERSION="5.0",
            CODE_SIGN_IDENTITY="-", CODE_SIGN_STYLE="Manual", PRODUCT_NAME="$(TARGET_NAME)")
app = dict(PRODUCT_BUNDLE_IDENTIFIER="it.locale.batteriasana", INFOPLIST_FILE="App/Info.plist",
           LD_RUNPATH_SEARCH_PATHS="@executable_path/../Frameworks",
           PRODUCT_NAME="Flux", ASSETCATALOG_COMPILER_APPICON_NAME="AppIcon")
wid = dict(PRODUCT_BUNDLE_IDENTIFIER="it.locale.batteriasana.widget", INFOPLIST_FILE="Widget/Info.plist",
           CODE_SIGN_ENTITLEMENTS="Widget/Widget.entitlements", SKIP_INSTALL="YES",
           APPLICATION_EXTENSION_API_ONLY="YES", OTHER_LDFLAGS="-framework AppIntents",
           LD_RUNPATH_SEARCH_PATHS="@executable_path/../Frameworks")
o, refs, sa, sw = [], [], [], []
for n, p in enumerate(sorted(glob.glob("Shared/*.swift") + glob.glob("App/*.swift") + glob.glob("Widget/*.swift"))):
    f = f"F{n}"; refs.append(f)
    o.append(f'{f} = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "{p}"; sourceTree = SOURCE_ROOT;}};')
    for prefix, lst, skip in (("A", sa, "Widget/"), ("W", sw, "App/")):
        if not p.startswith(skip):
            o.append(f'{prefix}{n} = {{isa = PBXBuildFile; fileRef = {f};}};'); lst.append(f"{prefix}{n}")
o.append('IC = {isa = PBXFileReference; lastKnownFileType = folder.iconcomposer.icon; path = "App/AppIcon.icon"; sourceTree = SOURCE_ROOT;};')
o.append('ICB = {isa = PBXBuildFile; fileRef = IC;};')
o.append('PA = {isa = PBXFileReference; explicitFileType = wrapper.application; path = Flux.app; sourceTree = BUILT_PRODUCTS_DIR;};')
o.append('PW = {isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; path = FluxWidget.appex; sourceTree = BUILT_PRODUCTS_DIR;};')
o.append('EB = {isa = PBXBuildFile; fileRef = PW; settings = {ATTRIBUTES = (RemoveHeadersOnCopy, );};};')
o.append(f'SA = {{isa = PBXSourcesBuildPhase; files = ({", ".join(sa)}, );}};')
o.append(f'SW = {{isa = PBXSourcesBuildPhase; files = ({", ".join(sw)}, );}};')
o.append('RA = {isa = PBXResourcesBuildPhase; files = (ICB, );};')
o.append('EMB = {isa = PBXCopyFilesBuildPhase; dstPath = ""; dstSubfolderSpec = 13; files = (EB, ); name = "Embed Extensions";};')
o.append('PX = {isa = PBXContainerItemProxy; containerPortal = PRJ; proxyType = 1; remoteGlobalIDString = TW; remoteInfo = FluxWidget;};')
o.append('DEP = {isa = PBXTargetDependency; target = TW; targetProxy = PX;};')
o.append('TA = {isa = PBXNativeTarget; name = Flux; productName = Flux; productType = "com.apple.product-type.application"; productReference = PA; buildPhases = (SA, RA, EMB, ); dependencies = (DEP, ); buildRules = (); buildConfigurationList = LA;};')
o.append('TW = {isa = PBXNativeTarget; name = FluxWidget; productName = FluxWidget; productType = "com.apple.product-type.app-extension"; productReference = PW; buildPhases = (SW, ); dependencies = (); buildRules = (); buildConfigurationList = LW;};')
o.append(f'G = {{isa = PBXGroup; children = ({", ".join(refs)}, IC, PA, PW, ); sourceTree = "<group>";}};')
o.append('PRJ = {isa = PBXProject; mainGroup = G; targets = (TA, TW, ); buildConfigurationList = LP; compatibilityVersion = "Xcode 14.0";};')
for l, c, d in [("LP", "CP", base), ("LA", "CA", app), ("LW", "CW", wid)]:
    o.append(cfg(c, d))
    o.append(f'{l} = {{isa = XCConfigurationList; buildConfigurations = ({c}, ); defaultConfigurationName = Release;}};')
os.makedirs("Flux.xcodeproj", exist_ok=True)
open("Flux.xcodeproj/project.pbxproj", "w").write(
    "// !$*UTF8*$!\n{archiveVersion = 1; classes = {}; objectVersion = 56; rootObject = PRJ; objects = {\n" + "\n".join(o) + "\n};}\n")
