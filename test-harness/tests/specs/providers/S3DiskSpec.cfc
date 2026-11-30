component extends="cbfs.models.testing.AbstractDiskSpec" {

	// The target provider name to test
	variables.providerName = "S3";
	// The concrete test must activate these in order for the tests to execute according to their disk features
	variables.publicDomain = createObject( "java", "java.lang.System" ).getEnv( "AWS_S3_PUBLIC_DOMAIN" );
	if ( isNull( variables.publicDomain ) ) {
		variables.publicDomain = createObject( "java", "java.lang.System" ).getProperty( "AWS_S3_PUBLIC_DOMAIN" );
	}

	variables.testFeatures = {
		symbolicLink : false,
		chmod        : isNull( publicDomain ) || !findNoCase( ":9090", publicDomain )
	};

	// Path prefix for handling concurrency during workflow engine tests
	variables.pathPrefix = createUUID() & "/";

	function run(){
		super.run();

		describe( "#variables.providerName# Provider Extended Specs", function(){
			beforeEach( function( currentSpec ){
				variables.disk         = getDisk();
				variables.publicDomain = disk.getProperties()[ "publicDomain" ];
			} );

			afterEach( function( currentSpec ){
				structAppend(
					disk.getProperties(),
					{ "publicDomain" : variables.publicDomain },
					true
				);
			} );

			// /********************************************************/
			// /** S3 Disk Custom Methods **/
			// /********************************************************/
			story( "Test S3Disk custom methods", function(){
				it( "Can provide a url using a custom public domain", function(){
					disk.getProperties()[ "publicDomain" ] = "cdn.cbfs-s3.com";
					var path = "test.txt";
					disk.create(
						path     : path,
						contents : "hola amigo!",
						metadata : {},
						overwrite: true
					);
					disk.getProperties()[ "publicDomain" ] = "cdn.cbfs-s3.com";
					disk.getProperties()[ "visibility" ] = "public";
					expect( find( disk.getProperties().publicDomain, disk.url( path ) ) ).toBeTrue();
				} );
			} )

			// /********************************************************/
			// /** Presigned URLs (BOX-184) **/
			// /********************************************************/
			describe( "presigned urls", function(){
				beforeEach( function( currentSpec ){
					variables.presignedPath = "box-184-" & createUUID() & ".txt";
					variables.bucketName    = disk.getProperties().bucketName;
					variables.endpointHost  = disk.getS3().getURLEndpointHostname();
					variables.sslEnabled    = disk.getS3().getSSL();

					disk.create(
						path      = variables.presignedPath,
						contents  = "BOX-184 presigned payload",
						overwrite = true
					);
				} );

				afterEach( function( currentSpec ){
					// delete() returns false when the object is already gone, so no guard needed
					disk.delete( variables.presignedPath );
				} );

				it( "builds a path-style url that does not put the bucket in the host", function(){
					var signedURL = disk.temporaryURL( variables.presignedPath );

					expect( signedURL ).toStartWith(
						( variables.sslEnabled ? "https://" : "http://" ) & variables.endpointHost & "/#variables.bucketName#/"
					);
					expect( signedURL ).toInclude( variables.presignedPath );
					expect( signedURL ).toInclude( "X-Amz-Signature=" );
					expect( signedURL ).notToInclude(
						"#variables.bucketName#.#variables.endpointHost#",
						"Presigned URLs must not use virtual-host style when urlStyle is path"
					);
				} );

				it( "produces a signed url that can actually download the file", function(){
					var signedURL = disk.temporaryURL( variables.presignedPath );

					cfhttp( url = "#signedURL#", result = "local.httpResponse" );

					expect( local.httpResponse.Responseheader.status_code ?: 0 ).toBe(
						"200",
						local.httpResponse.fileContent
					);
					expect( local.httpResponse.fileContent ).toBe( "BOX-184 presigned payload" );
				} );
			} );

			// /********************************************************/
			// /** Disks with a configured path (BOX-193) **/
			// /********************************************************/
			describe( "a disk with a configured path", function(){
				beforeEach( function( currentSpec ){
					// Build a sibling S3 disk over the same bucket/credentials, but with a
					// unique non-empty `path`, which is what triggered BOX-193.
					variables.pathDiskName   = "S3Path" & replace( createUUID(), "-", "", "all" );
					var properties           = structCopy( getDisk().getProperties() );
					variables.pathDiskPrefix = "cbfs-box-193-" & createUUID() & "/";
					properties[ "path" ]     = variables.pathDiskPrefix;

					getInstance( "DiskService@cbfs" ).register(
						name      : variables.pathDiskName,
						provider  : "S3",
						properties: properties
					);
					variables.pathDisk = getInstance( "DiskService@cbfs" ).get( variables.pathDiskName );
				} );

				afterEach( function( currentSpec ){
					// Clean up directly through the SDK by prefix. Do NOT call
					// deleteDirectory( "" ) here: an empty directory builds an empty prefix,
					// which would list and delete the entire bucket.
					try {
						variables.pathDisk
							.getS3()
							.getBucket(
								bucketName = variables.pathDisk.getProperties().bucketName,
								prefix     = variables.pathDiskPrefix,
								delimiter  = ""
							)
							.each( function( file ){
								variables.pathDisk
									.getS3()
									.deleteObject(
										bucketName = variables.pathDisk.getProperties().bucketName,
										uri        = file.key
									);
							} );
					} catch ( any e ) {
						// Best effort cleanup
					}
					getInstance( "DiskService@cbfs" ).unregister( variables.pathDiskName );
				} );

				it( "deletes every object under a directory, recursively", function(){
					var directory = "uploads";
					variables.pathDisk.createDirectory( directory );
					variables.pathDisk.create(
						path      = directory & "/one.txt",
						contents  = "one",
						overwrite = true
					);
					variables.pathDisk.createDirectory( directory & "/embedded" );
					variables.pathDisk.create(
						path      = directory & "/embedded/two.txt",
						contents  = "two",
						overwrite = true
					);

					// The report's symptom: the directories exist, but deleteDirectory()
					// silently deletes nothing and returns false.
					expect( variables.pathDisk.directoryExists( directory ) ).toBeTrue();
					expect( variables.pathDisk.deleteDirectory( directory, true ) ).toBeTrue();

					expect( variables.pathDisk.directoryExists( directory ) ).toBeFalse();
					expect( variables.pathDisk.exists( directory & "/one.txt" ) ).toBeFalse();
					expect( variables.pathDisk.exists( directory & "/embedded/two.txt" ) ).toBeFalse();
				} );

				it( "moves a file without leaving the source behind", function(){
					variables.pathDisk.create(
						path      = "move-source.txt",
						contents  = "move me",
						overwrite = true
					);

					variables.pathDisk.move( "move-source.txt", "move-destination.txt" );

					expect( variables.pathDisk.exists( "move-destination.txt" ) ).toBeTrue();
					expect( variables.pathDisk.exists( "move-source.txt" ) ).toBeFalse();
				} );

				it( "copies a file without touching the source", function(){
					// copy() resolved the ACL from a built key before, doubling the disk path
					// and 404ing on engines that surface failed HTTP requests.
					variables.pathDisk.create(
						path      = "copy-source.txt",
						contents  = "copy me",
						overwrite = true
					);

					variables.pathDisk.copy( "copy-source.txt", "copy-destination.txt" );

					expect( variables.pathDisk.exists( "copy-destination.txt" ) ).toBeTrue();
					expect( variables.pathDisk.exists( "copy-source.txt" ) ).toBeTrue();
				} );

				it( "copies a directory without re-applying the disk path", function(){
					variables.pathDisk.createDirectory( "dir-copy-source" );
					variables.pathDisk.create(
						path      = "dir-copy-source/file.txt",
						contents  = "dir copy",
						overwrite = true
					);

					expect( function(){
						variables.pathDisk.copyDirectory(
							source      = "dir-copy-source",
							destination = "dir-copy-destination"
						);
					} ).notToThrow();

					expect( variables.pathDisk.exists( "dir-copy-destination/file.txt" ) ).toBeTrue();
				} );

				it( "moves a directory recursively", function(){
					variables.pathDisk.createDirectory( "dir-move-source" );
					variables.pathDisk.createDirectory( "dir-move-source/nested" );
					variables.pathDisk.create(
						path      = "dir-move-source/nested/deep.txt",
						contents  = "deep",
						overwrite = true
					);

					variables.pathDisk.moveDirectory( "dir-move-source", "dir-move-destination" );

					expect( variables.pathDisk.exists( "dir-move-destination/nested/deep.txt" ) ).toBeTrue();
					expect( variables.pathDisk.exists( "dir-move-source/nested/deep.txt" ) ).toBeFalse();
				} );

				it( "lists nested contents recursively without re-applying the disk path", function(){
					variables.pathDisk.createDirectory( "recurse" );
					variables.pathDisk.createDirectory( "recurse/nested" );
					variables.pathDisk.create(
						path      = "recurse/nested/deep.txt",
						contents  = "deep",
						overwrite = true
					);

					// Before the fix, recursing into a subfolder passed the full key back
					// through directoryExists(), which doubled the prefix and threw.
					expect( function(){
						variables.pathDisk.allFiles( "recurse" );
					} ).notToThrow();

					var files = variables.pathDisk.allFiles( "recurse" );
					expect( files.len() ).toBe( 1 );
					expect( files[ 1 ].key ).toInclude( "recurse/nested/deep.txt" );
				} );
			} );
		} ); // end suite
	}

}
