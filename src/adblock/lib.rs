use adblock::lists::{FilterSet, ParseOptions};
use adblock::request::Request;
use adblock::Engine;
use std::ffi::{c_char, CStr, CString};

// Qt owns the input strings for the duration of each call. The interceptor
// holds a shared reference to the immutable engine until a lookup finishes.
unsafe fn text<'a>(s: *const c_char) -> &'a str {
    CStr::from_ptr(s).to_str().unwrap_or_default()
}

#[no_mangle]
pub unsafe extern "C" fn fiery_filters_new(rules: *const c_char) -> *mut Engine {
    let mut set = FilterSet::new(false);
    set.add_filter_list(text(rules).to_owned(), ParseOptions::default());
    Box::into_raw(Box::new(Engine::new_with_filter_set(set)))
}

#[no_mangle]
pub unsafe extern "C" fn fiery_filters_free(engine: *mut Engine) {
    drop(Box::from_raw(engine));
}

#[no_mangle]
pub unsafe extern "C" fn fiery_block(
    engine: &Engine,
    url: *const c_char,
    source: *const c_char,
    kind: *const c_char,
    method: *const c_char,
) -> bool {
    Request::new(text(url), text(source), text(kind), text(method))
        .is_ok_and(|request| engine.check_network_request(&request).should_block())
}

#[no_mangle]
pub unsafe extern "C" fn fiery_selectors(
    engine: &Engine,
    url: *const c_char,
    classes: *const c_char,
    ids: *const c_char,
) -> *mut c_char {
    let page = engine.url_cosmetic_resources(text(url));
    let mut selectors: Vec<_> = page.hide_selectors.into_iter().collect();
    if !page.generichide {
        let tokens = |s| {
            text(s)
                .split_whitespace()
                .map(str::to_owned)
                .collect::<Vec<_>>()
        };
        selectors.extend(engine.hidden_class_id_selectors(
            &tokens(classes),
            &tokens(ids),
            &page.exceptions,
        ));
    }
    CString::new(serde_json::to_string(&selectors).unwrap())
        .unwrap()
        .into_raw()
}

#[no_mangle]
pub unsafe extern "C" fn fiery_selectors_free(selectors: *mut c_char) {
    drop(CString::from_raw(selectors));
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn filters_by_type_party_and_site() {
        unsafe {
            let engine = fiery_filters_new(c"||ads.example.org^$script,third-party\nexample.com##.sponsor\n##.banner\nexample.com#@#.banner".as_ptr());
            let blocked = |site: &CStr, kind: &CStr| {
                fiery_block(
                    &*engine,
                    c"https://ads.example.org/file".as_ptr(),
                    site.as_ptr(),
                    kind.as_ptr(),
                    c"GET".as_ptr(),
                )
            };
            assert!(blocked(c"https://example.com", c"script"));
            assert!(!blocked(c"https://example.com", c"image"));
            assert!(!blocked(c"https://example.org", c"script"));
            let selectors = fiery_selectors(
                &*engine,
                c"https://example.com".as_ptr(),
                c"banner".as_ptr(),
                c"".as_ptr(),
            );
            assert_eq!(text(selectors), r#"[".sponsor"]"#);
            fiery_selectors_free(selectors);
            fiery_filters_free(engine);
        }
    }
}
