///|
fn test_push_u16_le(out : Array[Byte], value : Int32) -> Unit {
  out.push((value & 0xff).to_byte())
  out.push(((value >> 8) & 0xff).to_byte())
}

///|
fn test_push_u32_le(out : Array[Byte], value : Int32) -> Unit {
  out.push((value & 0xff).to_byte())
  out.push(((value >> 8) & 0xff).to_byte())
  out.push(((value >> 16) & 0xff).to_byte())
  out.push(((value >> 24) & 0xff).to_byte())
}

///|
fn test_push_bytes(out : Array[Byte], bytes : Bytes) -> Unit {
  for i = 0; i < bytes.length(); i = i + 1 {
    out.push(bytes[i])
  }
}

///|
fn test_bytes(out : Array[Byte]) -> Bytes {
  Bytes::from_array(FixedArray::makei(out.length(), fn(i) { out[i] }))
}

///|
fn test_zip_one_file(
  path : String,
  content : Bytes,
  compression : Int32,
) -> Bytes {
  let compressed = if compression == 8 {
    @zlib.deflate_compress(content)
  } else {
    content
  }
  let name = @utf8.encode(path[:])
  let out : Array[Byte] = []
  let local_offset = 0
  test_push_u32_le(out, 0x04034b50)
  test_push_u16_le(out, 20)
  test_push_u16_le(out, 0)
  test_push_u16_le(out, compression)
  test_push_u16_le(out, 0)
  test_push_u16_le(out, 0)
  test_push_u32_le(out, 0)
  test_push_u32_le(out, compressed.length())
  test_push_u32_le(out, content.length())
  test_push_u16_le(out, name.length())
  test_push_u16_le(out, 0)
  test_push_bytes(out, name)
  test_push_bytes(out, compressed)
  let central_offset = out.length()
  test_push_u32_le(out, 0x02014b50)
  test_push_u16_le(out, 20)
  test_push_u16_le(out, 20)
  test_push_u16_le(out, 0)
  test_push_u16_le(out, compression)
  test_push_u16_le(out, 0)
  test_push_u16_le(out, 0)
  test_push_u32_le(out, 0)
  test_push_u32_le(out, compressed.length())
  test_push_u32_le(out, content.length())
  test_push_u16_le(out, name.length())
  test_push_u16_le(out, 0)
  test_push_u16_le(out, 0)
  test_push_u16_le(out, 0)
  test_push_u16_le(out, 0)
  test_push_u32_le(out, 0)
  test_push_u32_le(out, local_offset)
  test_push_bytes(out, name)
  let central_size = out.length() - central_offset
  test_push_u32_le(out, 0x06054b50)
  test_push_u16_le(out, 0)
  test_push_u16_le(out, 0)
  test_push_u16_le(out, 1)
  test_push_u16_le(out, 1)
  test_push_u32_le(out, central_size)
  test_push_u32_le(out, central_offset)
  test_push_u16_le(out, 0)
  test_bytes(out)
}

///|
test "package cache path uses URI fragment as package file path" {
  let relative = package_cache_relative(
    "package://pkg.pkl-lang.org/github.com/mizchi/pkfire/pkfire@0.6.0#/Taskfile.pkl",
    "",
  )
  inspect(
    relative,
    content="github.com/mizchi/pkfire/pkfire@0.6.0/package/Taskfile.pkl",
  )
}

///|
test "package cache path strips checksum qualifier from package root" {
  let uri = "package://localhost:0/birds@0.5.0::sha256:b27206b80f4f227752b6f02143887f3ea41e554542cec38f7b572b987566c4de#/catalog/Swallow.pkl"
  inspect(
    package_cache_relative(uri, ""),
    content="birds@0.5.0/package/catalog/Swallow.pkl",
  )
  inspect(
    package_metadata_url_from_uri(uri).unwrap(),
    content="https://localhost:0/birds@0.5.0",
  )
}

///|
test "zip reader inflates deflated entries" {
  let zip = test_zip_one_file("dir/hello.pkl", b"x = 1\n", 8)
  let entries = read_zip_entries(zip)
  inspect(entries.length(), content="1")
  inspect(entries[0].path, content="dir/hello.pkl")
  inspect(@utf8.decode(entries[0].content[:]), content="x = 1\n")
}

///|
test "package zip accepts a root directory marker but rejects absolute files" {
  inspect(zip_entry_path_is_safe("/"), content="true")
  inspect(zip_entry_path_is_safe("/evil.pkl"), content="false")
}

///|
test "package fetch follows only HTTP redirect status codes" {
  inspect(is_http_redirect(200), content="false")
  inspect(is_http_redirect(301), content="true")
  inspect(is_http_redirect(302), content="true")
  inspect(is_http_redirect(303), content="true")
  inspect(is_http_redirect(307), content="true")
  inspect(is_http_redirect(308), content="true")
  inspect(is_http_redirect(304), content="false")
}

///|
test "YAML CLI defaults to omitting null properties and honors override" {
  let (_, _, default_omit_null) = extract_yaml_renderer_options(
    @pkl.ObjectValue([]),
  )
  inspect(default_omit_null, content="true")
  let (_, _, explicit_omit_null) = extract_yaml_renderer_options(
    @pkl.ObjectValue([
      {
        name: "output",
        value: @pkl.ObjectValue([
          {
            name: "renderer",
            value: @pkl.ObjectValue([
              {
                name: "omitNullProperties",
                value: @pkl.BoolValue(false),
                source: None,
                annotations: [],
              },
            ]),
            source: None,
            annotations: [],
          },
        ]),
        source: None,
        annotations: [],
      },
    ]),
  )
  inspect(explicit_omit_null, content="false")
}

///|
test "YAML null projection drops object and Dynamic entry nulls" {
  let dynamic_entries = @pkl.ObjectValue([
    {
      name: "@subscript$0",
      value: @pkl.ObjectValue([
        {
          name: "@key",
          value: @pkl.StringValue("Drop"),
          source: None,
          annotations: [],
        },
        {
          name: "@value",
          value: @pkl.NullValue,
          source: None,
          annotations: [],
        },
      ]),
      source: None,
      annotations: [],
    },
    {
      name: "@subscript$1",
      value: @pkl.ObjectValue([
        {
          name: "@key",
          value: @pkl.StringValue("Foo"),
          source: None,
          annotations: [],
        },
        {
          name: "@value",
          value: @pkl.StringValue("bar"),
          source: None,
          annotations: [],
        },
      ]),
      source: None,
      annotations: [],
    },
  ])
  let projected = strip_null_object_properties(
    @pkl.ObjectValue([
      { name: "Unused", value: @pkl.NullValue, source: None, annotations: [], },
      {
        name: "Metadata",
        value: dynamic_entries,
        source: None,
        annotations: [],
      },
    ]),
  )
  inspect(
    @pkl.render_value_as_yaml(projected),
    content=(
      #|Metadata:
      #|  Foo: bar
      #|
    ),
  )
}

///|
test "bare triple-dot resolves the nearest ancestor module with the same name" {
  let resolved = resolve_import_path(
    "cmd/mpkl/testdata/ellipsis/team/app/acc/overrides.pkl", "...",
  )
  inspect(resolved, content="cmd/mpkl/testdata/ellipsis/team/app/overrides.pkl")
}

///|
test "triple-dot path resolves from a package fragment ancestor" {
  @pkl.configure_sandbox_package_caches(["cmd/mpkl/testdata/wasm/package-cache"])
  let resolved = resolve_import_path(
    "projectpackage://pkg.pkl-lang.org/github.com/mizchi/pkfire/pkfire@0.6.0#/tasks/build/Taskfile.pkl",
    ".../lib.pkl",
  )
  inspect(
    resolved,
    content="projectpackage://pkg.pkl-lang.org/github.com/mizchi/pkfire/pkfire@0.6.0#/lib.pkl",
  )
  @pkl.configure_sandbox_package_caches([])
}

///|
test "read glob scanner supports recursive globstar" {
  let resources = glob_resources_from(
    "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/basic/readGlob.pkl",
    "../../input-helper/globtest/**.pkl",
  )
  inspect(resources.length(), content="4")
  inspect(
    resources[0].uri,
    content="../../input-helper/globtest/module with [weird] ~!characters.pkl",
  )
  inspect(
    resources[3].uri,
    content="../../input-helper/globtest/child/moduleC.pkl",
  )
  inspect(
    resources[0].resource_uri,
    content="file:///$snippetsDir/input-helper/globtest/module%20with%20%5Bweird%5D%20~!characters.pkl",
  )
}

///|
test "read glob scanner preserves globstar parent visible prefix" {
  let resources = glob_resources_from(
    "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/basic/importGlob.pkl",
    "../../input-helper/globtest/**/../*.pkl",
  )
  inspect(resources.length(), content="3")
  inspect(
    resources[0].uri,
    content="../../input-helper/globtest/child/../module with [weird] ~!characters.pkl",
  )
  inspect(
    resources[2].uri,
    content="../../input-helper/globtest/child/../moduleB.pkl",
  )
}

///|
test "import glob scanner includes directory matches for deferred loading" {
  let from = "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/basic/importGlob.pkl"
  let empty = import_glob_scan_from(from, "").uris
  inspect(empty.length(), content="1")
  inspect(empty[0], content="")
  let direct_scan = import_glob_scan_from(from, "../../input-helper/globtest")
  let direct = direct_scan.uris
  inspect(direct.length(), content="1")
  inspect(direct[0], content="../../input-helper/globtest")
  inspect(
    direct_scan.errors["../../input-helper/globtest"],
    content="I/O error loading module `file:///$snippetsDir/input-helper/globtest`. IOException: Is a directory",
  )
}

///|
test "import glob scanner treats escaped wildcard chars as literals" {
  let from = "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/basic/importGlob.pkl"
  let uris = import_glob_scan_from(
      from, "../../input-helper/globtest/module with \\[weird] ~!characters.pkl",
    ).uris
  inspect(uris.length(), content="1")
  inspect(
    uris[0],
    content="../../input-helper/globtest/module with [weird] ~!characters.pkl",
  )
}

///|
test "register expr io preloads string literal resource arguments for dynamic read" {
  @pkl.reset_sandbox_io_cache()
  let from = "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/basic/read.pkl"
  let source =
    #|local function doRead(uri) = read(uri)
    #|result = doRead("globtest/file2.txt").text
  let parsed = @pkl.parse_source(source)
  for binding in parsed.program.bindings {
    register_expr_io(from, binding.value)
  }
  let session = @pkl.AnalysisSession::new()
  session.set_source(from, source)
  guard session.eval_path(from) is @pkl.EvalOk(@pkl.ObjectValue(members)) else {
    panic()
  }
  guard members[0].value is @pkl.StringValue(text) else { panic() }
  inspect(text, content="file2\n")
  @pkl.reset_sandbox_io_cache()
}

///|
test "register expr io ignores strings that cannot be OS paths" {
  let parsed = @pkl.parse_source(
    (
      #|value = "\u{D800}"
      #|
    ),
  )
  for binding in parsed.program.bindings {
    register_expr_io("main.pkl", binding.value)
  }
}

///|
test "register expr io preloads string literal glob arguments for dynamic read star" {
  @pkl.reset_sandbox_io_cache()
  let from = "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/basic/readGlob.pkl"
  let source =
    #|local function doRead(pattern) = read*(pattern)
    #|result = doRead("globtest/file*.txt")
  let parsed = @pkl.parse_source(source)
  for binding in parsed.program.bindings {
    register_expr_io(from, binding.value)
  }
  let session = @pkl.AnalysisSession::new()
  session.set_source(from, source)
  guard session.eval_path(from) is @pkl.EvalOk(value) else { panic() }
  inspect(
    @pkl.render_value(value),
    content=(
      #|result {
      #|  ["globtest/file1.txt"] {
      #|    uri = "file:///$snippetsDir/input/basic/globtest/file1.txt"
      #|    text = """
      #|      file1
      #|      
      #|      """
      #|    base64 = "ZmlsZTEK"
      #|  }
      #|  ["globtest/file2.txt"] {
      #|    uri = "file:///$snippetsDir/input/basic/globtest/file2.txt"
      #|    text = """
      #|      file2
      #|      
      #|      """
      #|    base64 = "ZmlsZTIK"
      #|  }
      #|}
    ),
  )
  @pkl.reset_sandbox_io_cache()
}

///|
test "project dependency glob keeps @ visible keys with projectpackage resources" {
  @pkl.configure_sandbox_package_caches([
    "third_party/apple-pkl/pkl-commons-test/src/main/files/packages",
  ])
  let resources = glob_resources_from(
    "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/projects/project1/globbing.pkl",
    "@birds/catalog/*.pkl",
  )
  inspect(resources.length(), content="2")
  inspect(resources[0].uri, content="@birds/catalog/Ostrich.pkl")
  inspect(
    resources[0].resource_uri,
    content="projectpackage://localhost:0/birds@0.5.0#/catalog/Ostrich.pkl",
  )
  @pkl.configure_sandbox_package_caches([])
}

///|
test "Pkl 0.32.1 local project dependency dot-dot stays at dependency root" {
  let from = "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/projects/project1/localProject2.pkl"
  inspect(
    resolve_import_path(from, "@project2/../penguin.pkl"),
    content="third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/projects/project2/penguin.pkl",
  )
  inspect(
    resolve_import_path(from, "@project2/foo/../../penguin.pkl"),
    content="third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/projects/project2/penguin.pkl",
  )
  let resources = glob_resources_from(from, "@project2/../../*")
  inspect(resources.length(), content="3")
  inspect(resources[0].uri, content="@project2/../../PklProject")
  inspect(resources[2].uri, content="@project2/../../penguin.pkl")
  guard read_resource_from(from, "@project2/../../") is Some(directory) else {
    panic()
  }
  inspect(
    directory.text,
    content="penguin.pkl\nPklProject\nPklProject.deps.json\n",
  )
}

///|
test "package relative glob keeps relative keys with package resources" {
  @pkl.configure_sandbox_package_caches([
    "third_party/apple-pkl/pkl-commons-test/src/main/files/packages",
  ])
  let resources = glob_resources_from(
    "package://localhost:0/birds@0.5.0#/catalog.pkl", "catalog/*.pkl",
  )
  inspect(resources.length(), content="2")
  inspect(resources[0].uri, content="catalog/Ostrich.pkl")
  inspect(
    resources[0].resource_uri,
    content="package://localhost:0/birds@0.5.0#/catalog/Ostrich.pkl",
  )
  @pkl.configure_sandbox_package_caches([])
}

///|
test "package directory read returns sorted directory listing" {
  @pkl.configure_sandbox_package_caches([
    "third_party/apple-pkl/pkl-commons-test/src/main/files/packages",
  ])
  guard read_resource_from(
      "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/projects/project1/basic.pkl",
      "@birds/catalog",
    )
    is Some(resource) else {
    panic()
  }
  inspect(resource.uri, content="@birds/catalog")
  inspect(
    resource.resource_uri,
    content="projectpackage://localhost:0/birds@0.5.0#/catalog",
  )
  inspect(resource.text, content="Ostrich.pkl\nSwallow.pkl\n")
  @pkl.configure_sandbox_package_caches([])
}

///|
test "read glob scanner supports package globstar" {
  @pkl.configure_sandbox_package_caches([
    "third_party/apple-pkl/pkl-commons-test/src/main/files/packages",
  ])
  let resources = glob_resources_from(
    "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/basic/readGlob.pkl",
    "package://localhost:0/birds@0.5.0#/**.pkl",
  )
  inspect(resources.length(), content="6")
  inspect(
    resources[0].uri,
    content="package://localhost:0/birds@0.5.0#/Bird.pkl",
  )
  inspect(
    resources[3].uri,
    content="package://localhost:0/birds@0.5.0#/catalog/Ostrich.pkl",
  )
  inspect(resources[0].resource_uri, content=resources[0].uri)
  @pkl.configure_sandbox_package_caches([])
}

///|
test "package glob scanner keeps absolute URI escaping" {
  @pkl.configure_sandbox_package_caches([
    "third_party/apple-pkl/pkl-commons-test/src/main/files/packages",
  ])
  let uris = import_glob_scan_from(
      "third_party/apple-pkl/pkl-core/src/test/files/LanguageSnippetTests/input/basic/importGlob.pkl",
      "package://localhost:0/packageContainingWildcardCharacters@1.0.0#/name%20*",
    ).uris
  inspect(uris.length(), content="1")
  inspect(
    uris[0],
    content="package://localhost:0/packageContainingWildcardCharacters@1.0.0#/name%20with%20%5Bwildcard%5D!%20characters~~.pkl",
  )
  @pkl.configure_sandbox_package_caches([])
}
