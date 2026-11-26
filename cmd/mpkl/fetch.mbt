///|
pub async fn fetch_uri(url : String) -> String? {
  fetch_uri_bytes(url).map(bytes => @utf8.decode_lossy(bytes[:]))
}

///|
pub async fn fetch_uri_bytes(url : String) -> Bytes? {
  let mut current = url
  // The Pkl package registry redirects metadata requests to a CDN.
  for _ in 0..<5 {
    try {
      let (response, body) = @http.get(current[:])
      if is_http_redirect(response.code) {
        match response.headers.get(@http.CaseInsensitiveString("location")) {
          Some(next) => {
            current = next
            continue
          }
          None => {
            println(
              "http \{response.code} \{response.reason} fetching \{current} (no Location header)",
            )
            return None
          }
        }
      }
      if response.code < 200 || response.code >= 300 {
        println("http \{response.code} \{response.reason} fetching \{current}")
        return None
      }
      return Some(body.binary())
    } catch {
      e => {
        println("http fetch failed: \{e}")
        return None
      }
    }
  }
  println("http fetch failed: too many redirects (last url: \{current})")
  None
}
